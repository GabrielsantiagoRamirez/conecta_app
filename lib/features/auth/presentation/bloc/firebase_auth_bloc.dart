import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/firebase/firebase_auth_errors.dart';
import '../../../../core/firebase/firebase_auth_service.dart';
import '../../../../core/firebase/phone_country.dart';
import '../../../../core/location/app_location.dart';
import '../../../../core/location/location_permission_status.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/utils/input_validators.dart';
import '../../data/dtos/account_lookup_dto.dart';
import '../../domain/entities/auth_flow.dart';
import '../../data/dtos/firebase_auth_dtos.dart';
import '../../domain/repositories/auth_repository.dart';
import '../cubit/firebase_auth_state.dart';
import '../cubit/firebase_login_attempts.dart';
import 'firebase_auth_event.dart';

class FirebaseAuthBloc extends Bloc<FirebaseAuthEvent, FirebaseAuthState> {
  FirebaseAuthBloc(
    this._authRepository,
    this._firebaseAuth,
    this._locationService,
  ) : super(
        FirebaseAuthState(
          countryCode: CountryRegistration.defaultCountryCode(),
        ),
      ) {
    on<FirebaseAuthCaptureLocationRequested>(_onCaptureLocation);
    on<FirebaseAuthClearTransientErrorsRequested>(_onClearTransientErrors);
    on<FirebaseAuthSendPhoneCodeRequested>(_onSendPhoneCode);
    on<FirebaseAuthConfirmPhoneCodeRequested>(_onConfirmPhoneCode);
    on<FirebaseAuthGoogleRequested>(_onGoogle, transformer: droppable());
    on<FirebaseAuthCompleteExternalProfileRequested>(
      _onCompleteExternalProfile,
      transformer: droppable(),
    );
    on<FirebaseAuthLoginExistingRequested>(_onLoginExisting);
    on<FirebaseAuthRegisterProfileRequested>(
      _onRegisterProfile,
      transformer: droppable(),
    );
    on<FirebaseAuthRegisterWithEmailAccountRequested>(
      _onRegisterWithEmailAccount,
      transformer: droppable(),
    );
    on<FirebaseAuthMigrateLegacyEmailWithPasswordRequested>(
      _onMigrateLegacyEmailWithPassword,
    );
    on<FirebaseAuthCompleteLegacyEmailMigrationRequested>(
      _onCompleteLegacyEmailMigration,
    );
    on<FirebaseAuthLoginWithEmailRequested>(
      _onLoginWithEmail,
      transformer: droppable(),
    );
    on<FirebaseAuthSyncVerificationRequested>(_onSyncVerification);
    on<FirebaseAuthRestartPhoneFlowRequested>(_onRestartPhoneFlow);
    on<FirebaseAuthRestorePendingPhoneRegistrationRequested>(
      _onRestorePendingPhoneRegistration,
    );
    on<FirebaseAuthResendPhoneCodeRequested>(_onResendPhoneCode);
    on<FirebaseAuthResendEmailVerificationRequested>(
      _onResendEmailVerification,
    );
    on<FirebaseAuthMarkEmailVerificationSentRequested>(
      _onMarkEmailVerificationSent,
    );
    on<FirebaseAuthResendEmailVerificationWithFeedbackRequested>(
      _onResendEmailVerificationWithFeedback,
    );
    on<FirebaseAuthRequestPasswordRecoveryRequested>(
      _onRequestPasswordRecovery,
    );
    on<FirebaseAuthRecoverPasswordRequested>(_onRecoverPassword);
    on<FirebaseAuthPhoneCodeDelivered>(_onPhoneCodeDelivered);
    on<FirebaseAuthPhoneCredentialReceived>(_onPhoneCredentialReceived);
    on<FirebaseAuthPhoneVerificationFailed>(_onPhoneVerificationFailed);
  }

  final AuthRepository _authRepository;
  final FirebaseAuthService _firebaseAuth;
  final LocationService _locationService;

  DateTime? _emailVerificationResendAvailableAt;

  int get emailVerificationResendCooldownSeconds {
    final availableAt = _emailVerificationResendAvailableAt;
    if (availableAt == null) return 0;
    final remaining = availableAt.difference(DateTime.now()).inSeconds;
    return remaining > 0 ? remaining : 0;
  }

  bool get canResendEmailVerification =>
      emailVerificationResendCooldownSeconds == 0;

  void markEmailVerificationSent() {
    _emailVerificationResendAvailableAt = DateTime.now().add(
      const Duration(seconds: 60),
    );
  }

  Future<void> _completeWith<T>(
    FirebaseAuthResultEvent<T> event,
    Future<T> Function() body,
  ) async {
    try {
      event.complete(await body());
    } catch (error, stackTrace) {
      event.completeError(error, stackTrace);
      rethrow;
    }
  }

  Future<void> _onCaptureLocation(
    FirebaseAuthCaptureLocationRequested event,
    Emitter<FirebaseAuthState> emit,
  ) async {
    emit(state.copyWith(status: FirebaseAuthStatus.loading, clearError: true));
    try {
      final permission = await _locationService.permissionStatus();
      if (isClosed) return;
      if (permission != AppLocationPermissionStatus.granted) {
        await _locationService.requestPermission();
        if (isClosed) return;
      }
      AppLocation? location;
      try {
        location = await _locationService.currentLocation();
        if (isClosed) return;
      } catch (_) {
        location = await _locationService.lastKnownLocation();
        if (isClosed) return;
      }
      if (location == null) {
        emit(
          state.copyWith(status: FirebaseAuthStatus.initial, clearError: true),
        );
        return;
      }
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.initial,
          latitude: location.latitude,
          longitude: location.longitude,
          countryCode: state.countryCode.isEmpty
              ? CountryRegistration.defaultCountryCode()
              : state.countryCode,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.initial,
          errorMessage: _mapError(error),
        ),
      );
    }
  }

  void _onClearTransientErrors(
    FirebaseAuthClearTransientErrorsRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    emit(state.copyWith(clearError: true));
  }

  Future<void> _onSendPhoneCode(
    FirebaseAuthSendPhoneCodeRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _sendPhoneCode(
      countryCode: event.countryCode,
      nationalNumber: event.nationalNumber,
      resend: event.resend,
      lookup: event.lookup,
      emit: emit,
    );
  }

  Future<void> _sendPhoneCode({
    required String countryCode,
    required String nationalNumber,
    bool resend = false,
    AccountLookupResult? lookup,
    required Emitter<FirebaseAuthState> emit,
  }) async {
    final national = PhoneCountry.nationalDigits(
      countryCode: countryCode,
      rawInput: nationalNumber,
    );
    final e164 = PhoneCountry.toE164(
      countryCode: countryCode,
      nationalNumber: national,
    );
    final isLegacyMigration = lookup?.resolvedFlow == AuthFlow.legacyMigration;
    emit(
      state.copyWith(
        status: isLegacyMigration && !resend
            ? FirebaseAuthStatus.migrating
            : FirebaseAuthStatus.loading,
        channel: AuthSignupChannel.phone,
        countryCode: countryCode,
        phoneE164: e164,
        phoneNational: national,
        clearError: true,
        clearAuthMeta: true,
        clearCheckUser: true,
        lookupExists: lookup?.exists ?? false,
        lookupRequiresLink: lookup?.requiresFirebaseLink ?? false,
      ),
    );
    try {
      await _firebaseAuth.prepareForPhoneAuth();
      if (isClosed) return;
      await _firebaseAuth.verifyPhoneNumber(
        phoneNumber: e164,
        forceResendingToken: resend ? state.resendToken : null,
        onCodeSent: (verificationId, resendToken) {
          if (isClosed) return;
          add(
            FirebaseAuthPhoneCodeDelivered(
              verificationId: verificationId,
              resendToken: resendToken,
            ),
          );
        },
        onCompleted: (credential) {
          if (isClosed) return;
          add(FirebaseAuthPhoneCredentialReceived(credential));
        },
        onFailed: (error) {
          if (isClosed) return;
          add(FirebaseAuthPhoneVerificationFailed(error));
        },
      );
      if (isClosed) return;
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          errorMessage: _mapError(error),
        ),
      );
    }
  }

  Future<void> _onConfirmPhoneCode(
    FirebaseAuthConfirmPhoneCodeRequested event,
    Emitter<FirebaseAuthState> emit,
  ) async {
    final verificationId = state.verificationId;
    if (verificationId == null) {
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          errorMessage: 'Primero solicita el código SMS.',
        ),
      );
      return;
    }
    emit(state.copyWith(status: FirebaseAuthStatus.loading, clearError: true));
    try {
      final credential = await _firebaseAuth.signInWithPhoneCredential(
        verificationId: verificationId,
        smsCode: event.smsCode,
      );
      if (isClosed) return;
      await _afterPhoneSignIn(credential, emit);
      if (isClosed) return;
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          errorMessage: _mapError(error),
        ),
      );
    }
  }

  Future<void> _onPhoneCodeDelivered(
    FirebaseAuthPhoneCodeDelivered event,
    Emitter<FirebaseAuthState> emit,
  ) async {
    emit(
      state.copyWith(
        status: FirebaseAuthStatus.codeSent,
        verificationId: event.verificationId,
        resendToken: event.resendToken,
      ),
    );
  }

  Future<void> _onPhoneCredentialReceived(
    FirebaseAuthPhoneCredentialReceived event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completePhoneCredential(event.credential, emit);
  }

  Future<void> _onPhoneVerificationFailed(
    FirebaseAuthPhoneVerificationFailed event,
    Emitter<FirebaseAuthState> emit,
  ) async {
    emit(
      state.copyWith(
        status: FirebaseAuthStatus.failure,
        errorMessage: FirebaseAuthErrors.userMessage(event.error),
      ),
    );
  }

  Future<void> _completePhoneCredential(
    PhoneAuthCredential credential,
    Emitter<FirebaseAuthState> emit,
  ) async {
    emit(state.copyWith(status: FirebaseAuthStatus.loading, clearError: true));
    try {
      final userCredential = await _firebaseAuth.signInWithCredentialRecovering(
        credential,
      );
      if (isClosed) return;
      await _afterPhoneSignIn(userCredential, emit);
      if (isClosed) return;
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          errorMessage: _mapError(error),
        ),
      );
    }
  }

  Future<void> _afterPhoneSignIn(
    UserCredential credential,
    Emitter<FirebaseAuthState> emit,
  ) async {
    final token = await _firebaseAuth.freshIdToken();
    if (isClosed) return;
    final countryCode = state.countryCode.trim().isNotEmpty
        ? state.countryCode.trim().toUpperCase()
        : 'CO';
    final phoneForBackend = _preferredPhoneForBackend();
    final check = await _authRepository.firebaseCheckUser(
      firebaseIdToken: token,
      phone: phoneForBackend.isNotEmpty ? phoneForBackend : state.phoneNational,
      countryCode: phoneForBackend.startsWith('+') ? null : countryCode,
    );
    if (isClosed) return;
    check.when(
      success: (result) {
        if (kDebugMode) {
          debugPrint(
            '[AUTH] check-user exists=${result.exists} '
            'uid=${result.firebaseUid?.substring(0, 8)}… '
            'flow=${result.suggestedFlow}',
          );
        }
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.phoneVerified,
            userExists: result.exists,
            requiresFirebaseLink:
                result.requiresFirebaseLink || state.lookupRequiresLink,
            checkUserFirebaseUid: result.firebaseUid,
            checkUserPhone: result.phone ?? state.phoneE164,
            checkUserEmail: result.email,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: FirebaseAuthStatus.phoneVerified,
          userExists: false,
          requiresFirebaseLink: state.lookupRequiresLink,
          errorMessage: _mapError(error),
        ),
      ),
    );
  }

  /// Teléfono en E.164 para endpoints Firebase del backend.
  String _preferredPhoneForBackend() {
    final e164 = state.phoneE164?.trim();
    if (e164 != null && e164.isNotEmpty) return e164;
    final national = state.phoneNational?.trim();
    if (national == null || national.isEmpty) return '';
    return PhoneCountry.toE164(
      countryCode: state.countryCode,
      nationalNumber: national,
    );
  }

  String? _detectedCountry() {
    final latitude = state.latitude;
    final longitude = state.longitude;
    if (latitude != null && longitude != null) {
      final inferred = CountryRegistration.inferCountryCodeFromCoordinates(
        latitude: latitude,
        longitude: longitude,
      );
      if (inferred != null) return inferred;
    }
    return CountryRegistration.detectedCountryCode();
  }

  bool _isNotRegistered(Object error) {
    final mapped = ErrorMapper.fromObject(error);
    if (mapped.code == 'USER_NOT_REGISTERED') return true;
    final message = mapped.message.toLowerCase();
    return message.contains('user_not_registered') ||
        message.contains('no está registrado') ||
        message.contains('no esta registrado') ||
        message.contains('completa tu perfil') ||
        message.contains('firebase/register');
  }

  void _emitNeedsRegistration(
    Emitter<FirebaseAuthState> emit, {
    required bool googleMode,
    String? name,
    String? lastname,
    String? email,
    String? photoUrl,
  }) {
    emit(
      state.copyWith(
        status: FirebaseAuthStatus.phoneVerified,
        userExists: false,
        clearError: true,
        clearPhoneError: true,
        googleMode: googleMode,
        prefillName: name ?? '',
        prefillLastName: lastname ?? '',
        prefillEmail: email ?? '',
        googlePhotoUrl: photoUrl,
        registrationSeq: state.registrationSeq + 1,
      ),
    );
  }

  String _googleFailureMessage(GoogleContinueResult value) {
    if (value.errorCode == 'GOOGLE_EMAIL_NOT_VERIFIED') {
      return 'Tu cuenta de Google no tiene el correo verificado.';
    }
    if (value.errorCode == 'GOOGLE_TOKEN_REQUIRED') {
      return 'Vuelve a continuar con Google.';
    }
    final message = value.message?.trim();
    if (message == null || message.isEmpty) {
      return 'No pudimos continuar con Google.';
    }
    return message;
  }

  Future<void> _onGoogle(
    FirebaseAuthGoogleRequested event,
    Emitter<FirebaseAuthState> emit,
  ) async {
    emit(
      state.copyWith(
        status: FirebaseAuthStatus.loading,
        clearError: true,
        clearPhoneError: true,
      ),
    );
    var retriedToken = false;
    while (!isClosed) {
      try {
        final chosen = await _firebaseAuth.signInWithGoogle();
        if (isClosed) return;
        if (!chosen) {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.initial,
              clearError: true,
            ),
          );
          return;
        }
        final token = await _firebaseAuth.freshIdToken(forceRefresh: true);
        _firebaseAuth.noteIdTokenIssued();
        if (isClosed) return;
        final result = await _authRepository.continueWithGoogle(
          firebaseIdToken: token,
          countryCode: _detectedCountry(),
        );
        if (isClosed) return;
        final finished = await result.when(
          success: (value) async {
            if (value.isLogin) {
              emit(
                state.copyWith(
                  status: FirebaseAuthStatus.success,
                  authAction: value.session?.authAction ?? 'login',
                  linkedLegacy: value.session?.linkedLegacy ?? false,
                  googleMode: false,
                  clearError: true,
                ),
              );
              return true;
            }
            if (value.needsRegister) {
              final prefill = value.prefill;
              final user = _firebaseAuth.currentUser;
              final parts = (user?.displayName ?? '')
                  .trim()
                  .split(RegExp(r'\s+'))
                  .where((part) => part.isNotEmpty)
                  .toList();
              _emitNeedsRegistration(
                emit,
                googleMode: true,
                name: (prefill?.name ?? '').trim().isEmpty
                    ? (parts.isEmpty ? null : parts.first)
                    : prefill!.name,
                lastname: (prefill?.lastname ?? '').trim().isEmpty
                    ? (parts.length > 1 ? parts.sublist(1).join(' ') : null)
                    : prefill!.lastname,
                email: (prefill?.email ?? '').trim().isEmpty
                    ? user?.email
                    : prefill!.email,
                photoUrl: (prefill?.photoUrl ?? '').trim().isEmpty
                    ? user?.photoURL
                    : prefill!.photoUrl,
              );
              return true;
            }
            if (value.errorCode == 'GOOGLE_TOKEN_REQUIRED' && !retriedToken) {
              retriedToken = true;
              await _firebaseAuth.signOut();
              return false;
            }
            await _firebaseAuth.signOut();
            if (isClosed) return true;
            emit(
              state.copyWith(
                status: FirebaseAuthStatus.failure,
                errorMessage: _googleFailureMessage(value),
                googleMode: false,
              ),
            );
            return true;
          },
          failure: (error) async {
            await _firebaseAuth.signOut();
            if (isClosed) return true;
            emit(
              state.copyWith(
                status: FirebaseAuthStatus.failure,
                errorMessage: _mapError(error),
              ),
            );
            return true;
          },
        );
        if (finished) return;
      } catch (error) {
        if (isClosed) return;
        await _firebaseAuth.signOut();
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.failure,
            errorMessage: _mapError(error),
          ),
        );
        return;
      }
    }
  }

  Future<void> _onCompleteExternalProfile(
    FirebaseAuthCompleteExternalProfileRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(event, () async {
      final phone = event.phone?.trim() ?? '';
      if (phone.isNotEmpty) {
        final phoneError = InputValidators.phone(phone);
        if (phoneError != null) {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.initial,
              phoneFieldError: phoneError,
              phoneErrorSeq: state.phoneErrorSeq + 1,
              clearError: true,
              googleMode: state.googleMode,
            ),
          );
          return false;
        }
      }
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.loading,
          clearError: true,
          clearPhoneError: true,
        ),
      );
      try {
        final token = state.googleMode
            ? await _firebaseAuth.googleIdToken()
            : await _firebaseAuth.freshIdToken();
        if (isClosed) return false;
        final profile = <String, dynamic>{
          'name': event.firstName.trim(),
          'lastname': event.lastName.trim(),
          'email': event.email.trim(),
          'countryCode': event.countryCode,
          if (phone.isNotEmpty) 'phone': phone,
          if (event.documentType.trim().isNotEmpty)
            'documentType': event.documentType.trim(),
          if (event.identityDocument.trim().isNotEmpty)
            'identityDocument': event.identityDocument.trim(),
          if ((event.city ?? '').trim().isNotEmpty) 'city': event.city!.trim(),
          if ((event.region ?? '').trim().isNotEmpty)
            'region': event.region!.trim(),
          if ((event.department ?? '').trim().isNotEmpty)
            'department': event.department!.trim(),
          if ((event.province ?? '').trim().isNotEmpty)
            'province': event.province!.trim(),
          if ((event.cityCode ?? '').trim().isNotEmpty)
            'cityCode': event.cityCode!.trim(),
          if (state.latitude != null) 'latitude': state.latitude,
          if (state.longitude != null) 'longitude': state.longitude,
        };
        final result = await _authRepository.firebaseRegister(
          firebaseIdToken: token,
          profile: profile,
        );
        if (isClosed) return false;
        Object? failure;
        final ok = result.when(
          success: (session) {
            emit(
              state.copyWith(
                status: FirebaseAuthStatus.success,
                authAction: session.authAction ?? 'register',
                linkedLegacy: session.isLegacyLink,
              ),
            );
            return true;
          },
          failure: (error) {
            failure = error;
            return false;
          },
        );
        if (ok) return true;
        final message = _mapError(failure!);
        final lower = message.toLowerCase();
        if (lower.contains('telefono ya registrado') ||
            lower.contains('teléfono ya registrado')) {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.initial,
              googleMode: true,
              phoneFieldError: '$message Inicia sesión con ese número.',
              phoneErrorSeq: state.phoneErrorSeq + 1,
              clearError: true,
            ),
          );
          return false;
        }
        if (state.googleMode) await _firebaseAuth.signOut();
        if (isClosed) return false;
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.failure,
            errorMessage: message,
          ),
        );
        return false;
      } catch (error) {
        if (state.googleMode) await _firebaseAuth.signOut();
        if (isClosed) return false;
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.failure,
            errorMessage: _mapError(error),
          ),
        );
        return false;
      }
    });
  }

  Future<void> _onLoginExisting(
    FirebaseAuthLoginExistingRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _loginExisting(email: event.email, emit: emit),
    );
  }

  Future<bool> _loginExisting({
    String? email,
    required Emitter<FirebaseAuthState> emit,
  }) async {
    emit(state.copyWith(status: FirebaseAuthStatus.loading, clearError: true));
    try {
      final token = await _firebaseAuth.freshIdToken();
      if (isClosed) return false;
      final currentUid = _firebaseAuth.currentUser?.uid;
      final uidAlreadyLinked =
          state.checkUserFirebaseUid != null &&
          currentUid != null &&
          state.checkUserFirebaseUid == currentUid;

      final attempts = _firebaseLoginAttempts(
        userKnownToExist: state.userExists || state.requiresFirebaseLink,
        explicitEmail: email,
      );
      Object? lastError;

      for (final attempt in attempts) {
        if (kDebugMode) {
          final hint = attempt.email != null
              ? 'email=${attempt.email!.contains('@') ? attempt.email!.split('@').first.substring(0, attempt.email!.split('@').first.length.clamp(0, 6)) : attempt.email}…'
              : attempt.phone == null
              ? 'sin contacto'
              : 'phone=${attempt.phone!.length > 6 ? '${attempt.phone!.substring(0, 6)}…' : attempt.phone}';
          debugPrint('[AUTH] firebase/login intento ($hint)');
        }

        final result = await _authRepository.firebaseLogin(
          firebaseIdToken: token,
          phone: attempt.phone,
          email: attempt.email,
          countryCode: attempt.countryCode,
        );
        if (isClosed) return false;

        final ok = result.when(
          success: (session) {
            emit(
              state.copyWith(
                status: FirebaseAuthStatus.success,
                authAction: session.authAction,
                linkedLegacy: session.isLegacyLink,
              ),
            );
            return true;
          },
          failure: (error) {
            lastError = error;
            return false;
          },
        );
        if (ok) return true;
      }

      if (lastError == null) {
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.failure,
            errorMessage: 'No pudimos verificar tu sesión. Intenta nuevamente.',
          ),
        );
        return false;
      }

      if (_isNotRegistered(lastError!)) {
        final user = _firebaseAuth.currentUser;
        final parts = (user?.displayName ?? '').trim().split(RegExp(r'\s+'));
        final google =
            user?.providerData.any((item) => item.providerId == 'google.com') ??
            false;
        _emitNeedsRegistration(
          emit,
          googleMode: google,
          name: parts.isEmpty ? null : parts.first,
          lastname: parts.length > 1 ? parts.sublist(1).join(' ') : null,
          email: user?.email,
          photoUrl: user?.photoURL,
        );
        return false;
      }

      final friendly = _mapBackendAuthError(
        lastError!,
        uidAlreadyLinked: uidAlreadyLinked,
      );
      if (friendly.contains('no está activa')) {
        unawaited(_firebaseAuth.signOut());
        unawaited(_authRepository.clearLocalSession());
      }
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          errorMessage: friendly,
        ),
      );
      return false;
    } catch (error) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          errorMessage: _mapError(error),
        ),
      );
      return false;
    }
  }

  List<({String? phone, String? email, String? countryCode})>
  _firebaseLoginAttempts({
    required bool userKnownToExist,
    String? explicitEmail,
  }) {
    return FirebaseLoginAttempts.build(
      userKnownToExist: userKnownToExist,
      phoneE164: _preferredPhoneForBackend(),
      phoneNational: state.phoneNational,
      countryCode: state.countryCode,
      checkUserPhone: state.checkUserPhone,
      checkUserEmail: state.checkUserEmail,
      explicitEmail: explicitEmail,
    );
  }

  Future<void> _onRegisterProfile(
    FirebaseAuthRegisterProfileRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _registerProfile(
        firstName: event.firstName,
        lastName: event.lastName,
        email: event.email,
        identityDocument: event.identityDocument,
        documentType: event.documentType,
        city: event.city,
        department: event.department,
        region: event.region,
        province: event.province,
        cityCode: event.cityCode,
        password: event.password,
        contactPhoneNational: event.contactPhoneNational,
        contactCountryCode: event.contactCountryCode,
        skipEmailLink: event.skipEmailLink,
        emit: emit,
      ),
    );
  }

  Future<bool> _registerProfile({
    required String firstName,
    required String lastName,
    required String email,
    required String identityDocument,
    required String documentType,
    String? city,
    String? department,
    String? region,
    String? province,
    String? cityCode,
    String? password,
    String? contactPhoneNational,
    String? contactCountryCode,
    bool skipEmailLink = false,
    required Emitter<FirebaseAuthState> emit,
  }) async {
    emit(
      state.copyWith(
        status: FirebaseAuthStatus.loading,
        clearError: true,
        channel: skipEmailLink
            ? AuthSignupChannel.email
            : AuthSignupChannel.phone,
      ),
    );
    try {
      final trimmedEmail = email.trim();
      if (!skipEmailLink && trimmedEmail.isNotEmpty) {
        if (!trimmedEmail.contains('@') || !trimmedEmail.contains('.')) {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.failure,
              errorMessage: 'Ingresa un correo válido o déjalo vacío.',
            ),
          );
          return false;
        }
        await _firebaseAuth.linkEmailToCurrentUser(trimmedEmail);
        if (isClosed) return false;
        await _firebaseAuth.sendEmailVerification();
        if (isClosed) return false;
        markEmailVerificationSent();
      }
      final token = await _firebaseAuth.freshIdToken();
      if (isClosed) return false;
      final countryCode = (contactCountryCode ?? state.countryCode).isNotEmpty
          ? (contactCountryCode ?? state.countryCode)
          : CountryRegistration.inferFromPhone(state.phoneE164 ?? '');
      final phoneForProfile = skipEmailLink
          ? _digitsOnly(contactPhoneNational ?? '')
          : (state.phoneNational ?? state.phoneE164);
      final profile = <String, dynamic>{
        if (phoneForProfile != null && phoneForProfile.trim().isNotEmpty)
          'phone': phoneForProfile,
        'countryCode': countryCode,
        'name': firstName.trim(),
        'lastname': lastName.trim(),
        'documentType': documentType,
        'identityDocument': identityDocument.trim(),
        if (trimmedEmail.isNotEmpty) 'email': trimmedEmail,
        if (state.latitude != null) 'latitude': state.latitude,
        if (state.longitude != null) 'longitude': state.longitude,
        if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
        if (department != null && department.trim().isNotEmpty)
          'department': department.trim(),
        if (region != null && region.trim().isNotEmpty) 'region': region.trim(),
        if (province != null && province.trim().isNotEmpty)
          'province': province.trim(),
        if (cityCode != null && cityCode.trim().isNotEmpty)
          'cityCode': cityCode.trim(),
      };
      final result = await _authRepository.firebaseRegister(
        firebaseIdToken: token,
        profile: profile,
      );
      if (isClosed) return false;
      return await result.when(
        success: (session) {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.success,
              authAction: session.authAction ?? 'register',
              linkedLegacy: session.isLegacyLink,
            ),
          );
          return true;
        },
        failure: (error) async {
          final message = _mapError(error);
          if (message.toLowerCase().contains('firebase/login')) {
            return _loginExisting(
              email: trimmedEmail.isEmpty ? null : trimmedEmail,
              emit: emit,
            );
          }
          if (skipEmailLink) {
            await _firebaseAuth.rollbackRecentRegistration();
            if (isClosed) return false;
          }
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.failure,
              channel: skipEmailLink
                  ? AuthSignupChannel.email
                  : AuthSignupChannel.phone,
              errorMessage: message,
            ),
          );
          return false;
        },
      );
    } catch (error) {
      if (skipEmailLink) {
        await _firebaseAuth.rollbackRecentRegistration();
      }
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          channel: skipEmailLink ? AuthSignupChannel.email : state.channel,
          errorMessage: _mapError(error),
        ),
      );
      return false;
    }
  }

  Future<void> _onRegisterWithEmailAccount(
    FirebaseAuthRegisterWithEmailAccountRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _registerWithEmailAccount(
        email: event.email,
        password: event.password,
        firstName: event.firstName,
        lastName: event.lastName,
        countryCode: event.countryCode,
        identityDocument: event.identityDocument,
        documentType: event.documentType,
        city: event.city,
        department: event.department,
        region: event.region,
        province: event.province,
        cityCode: event.cityCode,
        emit: emit,
      ),
    );
  }

  Future<bool> _registerWithEmailAccount({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String countryCode,
    required String identityDocument,
    required String documentType,
    String? city,
    String? department,
    String? region,
    String? province,
    String? cityCode,
    required Emitter<FirebaseAuthState> emit,
  }) async {
    emit(
      state.copyWith(
        status: FirebaseAuthStatus.loading,
        channel: AuthSignupChannel.email,
        clearError: true,
        clearAuthMeta: true,
      ),
    );
    try {
      await _firebaseAuth.createUserWithEmail(email: email, password: password);
      if (isClosed) return false;
      await _firebaseAuth.sendEmailVerification();
      if (isClosed) return false;
      markEmailVerificationSent();
      return await _registerProfile(
        firstName: firstName,
        lastName: lastName,
        email: email,
        identityDocument: identityDocument,
        documentType: documentType,
        city: city,
        department: department,
        region: region,
        province: province,
        cityCode: cityCode,
        contactCountryCode: countryCode,
        skipEmailLink: true,
        emit: emit,
      );
    } catch (error) {
      await _firebaseAuth.rollbackRecentRegistration();
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          channel: AuthSignupChannel.email,
          errorMessage: _mapError(error),
        ),
      );
      return false;
    }
  }

  Future<void> _onMigrateLegacyEmailWithPassword(
    FirebaseAuthMigrateLegacyEmailWithPasswordRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _migrateLegacyEmailWithPassword(
        email: event.email,
        password: event.password,
        emit: emit,
      ),
    );
  }

  /// Flujo B.1: valida contraseña legacy, crea usuario Firebase y envía verificación.
  Future<bool> _migrateLegacyEmailWithPassword({
    required String email,
    required String password,
    required Emitter<FirebaseAuthState> emit,
  }) async {
    emit(
      state.copyWith(
        status: FirebaseAuthStatus.migrating,
        channel: AuthSignupChannel.email,
        clearError: true,
      ),
    );

    // Evita JWT legacy viejo sin disparar FCM/logout remoto.
    await _authRepository.clearLocalSession();
    if (isClosed) return false;

    final validation = await _authRepository.validateLegacyCredentials(
      email: email,
      password: password,
    );
    if (isClosed) return false;

    final validated = validation.when(
      success: (_) => true,
      failure: (error) {
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
        return false;
      },
    );
    if (!validated) return false;

    try {
      await _firebaseAuth.signOut();
      if (isClosed) return false;
      try {
        await _firebaseAuth.createUserWithEmail(
          email: email,
          password: password,
        );
        if (isClosed) return false;
      } on FirebaseAuthException catch (error) {
        if (error.code == 'email-already-in-use') {
          await _firebaseAuth.signInWithEmail(email: email, password: password);
          if (isClosed) return false;
        } else {
          rethrow;
        }
      }
      await _firebaseAuth.sendEmailVerification();
      if (isClosed) return false;
      markEmailVerificationSent();
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.emailVerificationPending,
          clearError: true,
        ),
      );
      return true;
    } catch (error) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          errorMessage: _mapError(error),
        ),
      );
      return false;
    }
  }

  Future<void> _onCompleteLegacyEmailMigration(
    FirebaseAuthCompleteLegacyEmailMigrationRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _completeLegacyEmailMigration(
        email: event.email,
        password: event.password,
        emit: emit,
      ),
    );
  }

  /// Tras confirmar el correo en Firebase: login y vinculación legacy.
  Future<bool> _completeLegacyEmailMigration({
    required String email,
    required String password,
    required Emitter<FirebaseAuthState> emit,
  }) async {
    emit(state.copyWith(status: FirebaseAuthStatus.loading, clearError: true));
    final trimmedEmail = email.trim();
    try {
      if (!_firebaseAuth.isSignedIn) {
        await _firebaseAuth.signInWithEmail(
          email: trimmedEmail,
          password: password,
        );
        if (isClosed) return false;
      }
      await _firebaseAuth.reloadUser();
      if (isClosed) return false;
      if (!_firebaseAuth.isEmailVerified) {
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.emailVerificationPending,
            errorMessage:
                'Aún no confirmamos tu correo. Revisa tu bandeja e intenta de nuevo.',
          ),
        );
        return false;
      }

      // ID token con claims actualizados (email_verified).
      final token = await _firebaseAuth.freshIdToken(forceRefresh: true);
      if (isClosed) return false;

      final check = await _authRepository.firebaseCheckUser(
        firebaseIdToken: token,
        email: trimmedEmail,
      );
      if (isClosed) return false;
      final checkOk = check.when(
        success: (_) => true,
        failure: (error) {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.emailVerificationPending,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
          return false;
        },
      );
      if (!checkOk) return false;

      final result = await _authRepository.firebaseLogin(
        firebaseIdToken: token,
        email: trimmedEmail,
      );
      if (isClosed) return false;
      return await result.when(
        success: (session) {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.success,
              authAction: session.authAction,
              linkedLegacy: session.isLegacyLink,
              clearError: true,
            ),
          );
          return true;
        },
        failure: (error) {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.emailVerificationPending,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
          return false;
        },
      );
    } catch (error) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.emailVerificationPending,
          errorMessage: _mapError(error),
        ),
      );
      return false;
    }
  }

  Future<void> _onLoginWithEmail(
    FirebaseAuthLoginWithEmailRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _loginWithEmail(
        email: event.email,
        password: event.password,
        emitFailure: event.emitFailure,
        emit: emit,
      ),
    );
  }

  Future<bool> _loginWithEmail({
    required String email,
    required String password,
    bool emitFailure = true,
    required Emitter<FirebaseAuthState> emit,
  }) async {
    emit(
      state.copyWith(
        status: FirebaseAuthStatus.loading,
        channel: AuthSignupChannel.email,
        clearError: true,
      ),
    );
    try {
      await _firebaseAuth.signInWithEmail(email: email, password: password);
      if (isClosed) return false;
      final token = await _firebaseAuth.freshIdToken(forceRefresh: true);
      if (isClosed) return false;
      final result = await _authRepository.firebaseLogin(
        firebaseIdToken: token,
        email: email.trim(),
      );
      if (isClosed) return false;
      return await result.when(
        success: (session) async {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.success,
              authAction: session.authAction,
              linkedLegacy: session.isLegacyLink,
            ),
          );
          return true;
        },
        failure: (error) async {
          if (ErrorMapper.fromObject(error).code ==
              'EMAIL_VERIFICATION_REQUIRED') {
            String? verificationError;
            try {
              await _firebaseAuth.sendEmailVerification();
              if (isClosed) return false;
              markEmailVerificationSent();
            } catch (sendError) {
              verificationError = _mapError(sendError);
            }
            if (isClosed) return false;
            emit(
              state.copyWith(
                status: FirebaseAuthStatus.emailVerificationPending,
                errorMessage: verificationError,
              ),
            );
            return false;
          }
          if (_isNotRegistered(error)) {
            final user = _firebaseAuth.currentUser;
            final parts = (user?.displayName ?? '').trim().split(
              RegExp(r'\s+'),
            );
            _emitNeedsRegistration(
              emit,
              googleMode: false,
              name: parts.where((part) => part.isNotEmpty).isEmpty
                  ? null
                  : parts.first,
              lastname: parts.length > 1 ? parts.sublist(1).join(' ') : null,
              email: email.trim(),
              photoUrl: user?.photoURL,
            );
            return false;
          }
          if (emitFailure) {
            emit(
              state.copyWith(
                status: FirebaseAuthStatus.failure,
                channel: AuthSignupChannel.email,
                errorMessage: FirebaseAuthErrors.userMessage(error),
              ),
            );
          } else {
            emit(
              state.copyWith(
                status: FirebaseAuthStatus.initial,
                clearError: true,
              ),
            );
          }
          return false;
        },
      );
    } catch (error) {
      if (isClosed) return false;
      if (emitFailure) {
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.failure,
            channel: AuthSignupChannel.email,
            errorMessage: _mapError(error),
          ),
        );
      } else {
        emit(
          state.copyWith(status: FirebaseAuthStatus.initial, clearError: true),
        );
      }
      return false;
    }
  }

  Future<void> _onSyncVerification(
    FirebaseAuthSyncVerificationRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _syncVerification(email: event.email, emit: emit),
    );
  }

  Future<bool> _syncVerification({
    String? email,
    required Emitter<FirebaseAuthState> emit,
  }) async {
    emit(state.copyWith(status: FirebaseAuthStatus.loading, clearError: true));
    try {
      await _firebaseAuth.reloadUser();
      if (isClosed) return false;
      final token = await _firebaseAuth.freshIdToken();
      if (isClosed) return false;
      final result = await _authRepository.firebaseSyncVerification(
        firebaseIdToken: token,
        phone: state.phoneNational,
        email: email,
        countryCode: state.countryCode,
      );
      if (isClosed) return false;
      return await result.when(
        success: (_) {
          emit(state.copyWith(status: FirebaseAuthStatus.success));
          return true;
        },
        failure: (error) {
          emit(
            state.copyWith(
              status: FirebaseAuthStatus.failure,
              errorMessage: FirebaseAuthErrors.userMessage(error),
            ),
          );
          return false;
        },
      );
    } catch (error) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: FirebaseAuthStatus.failure,
          errorMessage: _mapError(error),
        ),
      );
      return false;
    }
  }

  void _onRestartPhoneFlow(
    FirebaseAuthRestartPhoneFlowRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    emit(const FirebaseAuthState());
  }

  void _onRestorePendingPhoneRegistration(
    FirebaseAuthRestorePendingPhoneRegistrationRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    emit(
      FirebaseAuthState(
        status: FirebaseAuthStatus.phoneVerified,
        phoneNational: event.phoneNational,
        phoneE164: event.phoneE164,
        countryCode: event.countryCode,
        userExists: false,
      ),
    );
  }

  Future<void> _onResendPhoneCode(
    FirebaseAuthResendPhoneCodeRequested event,
    Emitter<FirebaseAuthState> emit,
  ) async {
    final national = state.phoneNational;
    final country = state.countryCode;
    if (national == null || national.isEmpty) return;
    await _sendPhoneCode(
      countryCode: country,
      nationalNumber: national,
      resend: true,
      lookup: state.lookupRequiresLink
          ? AccountLookupResult(
              exists: state.lookupExists,
              suggestedFlow: 'firebase_phone',
              requiresFirebaseLink: state.lookupRequiresLink,
              hasFirebaseUid: false,
            )
          : null,
      emit: emit,
    );
    if (isClosed) return;
  }

  Future<void> _onResendEmailVerification(
    FirebaseAuthResendEmailVerificationRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(event, () => _resendEmailVerification(emit));
  }

  Future<bool> _resendEmailVerification(Emitter<FirebaseAuthState> emit) async {
    final result = await _resendEmailVerificationWithFeedback(emit);
    if (isClosed) return false;
    return result.success;
  }

  void _onMarkEmailVerificationSent(
    FirebaseAuthMarkEmailVerificationSentRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    markEmailVerificationSent();
  }

  Future<void> _onResendEmailVerificationWithFeedback(
    FirebaseAuthResendEmailVerificationWithFeedbackRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _resendEmailVerificationWithFeedback(emit),
    );
  }

  Future<({bool success, String? errorMessage})>
  _resendEmailVerificationWithFeedback(Emitter<FirebaseAuthState> emit) async {
    if (_firebaseAuth.isEmailVerified) {
      return (success: true, errorMessage: null);
    }

    final cooldown = emailVerificationResendCooldownSeconds;
    if (cooldown > 0) {
      return (
        success: false,
        errorMessage: 'Espera ${cooldown}s antes de reenviar el correo.',
      );
    }

    try {
      await _firebaseAuth.sendEmailVerification();
      if (isClosed) return (success: false, errorMessage: null);
      markEmailVerificationSent();
      return (success: true, errorMessage: null);
    } on FirebaseAuthException catch (error) {
      if (isClosed) return (success: false, errorMessage: null);
      final message = error.code == 'too-many-requests'
          ? 'Has solicitado varios correos en poco tiempo. '
                'Intenta nuevamente más tarde.'
          : FirebaseAuthErrors.userMessage(error);
      emit(state.copyWith(errorMessage: message));
      return (success: false, errorMessage: message);
    } catch (error) {
      if (isClosed) return (success: false, errorMessage: null);
      final message = _mapError(error);
      emit(state.copyWith(errorMessage: message));
      return (success: false, errorMessage: message);
    }
  }

  Future<void> _onRequestPasswordRecovery(
    FirebaseAuthRequestPasswordRecoveryRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _requestPasswordRecovery(event.email, emit),
    );
  }

  Future<({bool success, String message})> _requestPasswordRecovery(
    String email,
    Emitter<FirebaseAuthState> emit,
  ) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || InputValidators.email(trimmed) != null) {
      return (success: false, message: 'Ingresa un correo electrónico válido.');
    }
    emit(
      state.copyWith(
        status: FirebaseAuthStatus.loading,
        channel: AuthSignupChannel.email,
        clearError: true,
      ),
    );
    final result = await _authRepository.requestPasswordRecovery(trimmed);
    if (isClosed) return (success: false, message: '');
    return result.when(
      success: (_) {
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.initial,
            channel: AuthSignupChannel.email,
            clearError: true,
          ),
        );
        return (
          success: true,
          message:
              'Si el correo está registrado, te enviamos un código de 6 dígitos. '
              'Revisa tu bandeja y spam.',
        );
      },
      failure: (error) {
        final message = UserErrorMessage.from(error);
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.failure,
            channel: AuthSignupChannel.email,
            errorMessage: message,
          ),
        );
        return (success: false, message: message);
      },
    );
  }

  Future<void> _onRecoverPassword(
    FirebaseAuthRecoverPasswordRequested event,
    Emitter<FirebaseAuthState> emit,
  ) {
    return _completeWith(
      event,
      () => _recoverPassword(
        email: event.email,
        code: event.code,
        newPassword: event.newPassword,
        emit: emit,
      ),
    );
  }

  Future<({bool success, String message})> _recoverPassword({
    required String email,
    required String code,
    required String newPassword,
    required Emitter<FirebaseAuthState> emit,
  }) async {
    final trimmed = email.trim();
    final otp = code.replaceAll(RegExp(r'\D'), '');
    if (trimmed.isEmpty || InputValidators.email(trimmed) != null) {
      return (success: false, message: 'Ingresa un correo electrónico válido.');
    }
    if (otp.length != 6) {
      return (success: false, message: 'Ingresa el código de 6 dígitos.');
    }
    final passwordError = InputValidators.password(newPassword);
    if (passwordError != null) {
      return (success: false, message: passwordError);
    }

    emit(
      state.copyWith(
        status: FirebaseAuthStatus.loading,
        channel: AuthSignupChannel.email,
        clearError: true,
      ),
    );
    final result = await _authRepository.recoverPassword(
      email: trimmed,
      code: otp,
      newPassword: newPassword,
    );
    if (isClosed) return (success: false, message: '');
    return result.when(
      success: (_) {
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.initial,
            channel: AuthSignupChannel.email,
            clearError: true,
          ),
        );
        return (
          success: true,
          message: 'Contraseña actualizada correctamente.',
        );
      },
      failure: (error) {
        final message = UserErrorMessage.from(error);
        emit(
          state.copyWith(
            status: FirebaseAuthStatus.failure,
            channel: AuthSignupChannel.email,
            errorMessage: message,
          ),
        );
        return (success: false, message: message);
      },
    );
  }

  String _digitsOnly(String value) => value.replaceAll(RegExp(r'\D'), '');

  String _mapError(Object error) {
    if (error is FirebaseAuthException) {
      return FirebaseAuthErrors.userMessage(error);
    }
    return UserErrorMessage.from(ErrorMapper.fromObject(error));
  }

  String _mapBackendAuthError(Object error, {bool uidAlreadyLinked = false}) {
    final message = UserErrorMessage.from(ErrorMapper.fromObject(error));
    final lower = message.toLowerCase();
    if (lower.contains('inactiv') || lower.contains('bloquead')) {
      return 'Tu cuenta no está activa. Contacta soporte.';
    }
    if (lower.contains('vinculad')) {
      if (uidAlreadyLinked) {
        return 'No pudimos completar tu inicio de sesión. '
            'Tu número ya está verificado; contacta soporte si persiste.';
      }
      return 'Este número ya está asociado a otra cuenta. '
          'Contacta soporte si crees que es un error.';
    }
    return message;
  }
}
