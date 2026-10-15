import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/firebase/firebase_auth_service.dart';
import '../../../../core/result/result.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../wallet/domain/entities/ciervo_wallet_identity.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';
import 'profile_event.dart';
import 'profile_state.dart';

export 'profile_event.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc(this._profileRepository, this._walletRepository)
    : super(const ProfileState()) {
    on<ProfileLoad>(_onLoad);
    on<ProfileRefreshCiervoId>(_onRefreshCiervoId);
    on<ProfileUpdate>(_onUpdate, transformer: droppable());
    on<ProfileUploadPhoto>(_onUploadPhoto, transformer: droppable());
    on<ProfileVerifyEmailWithCode>(
      _onVerifyEmailWithCode,
      transformer: droppable(),
    );
    on<ProfileOpenEmailVerification>(_onOpenEmailVerification);
    on<ProfileSyncFirebaseVerification>(
      _onSyncFirebaseVerification,
      transformer: droppable(),
    );
    on<ProfileSendEmailCode>(_onSendEmailCode, transformer: droppable());
    on<ProfileConfirmPhone>(_onConfirmPhone, transformer: droppable());
    on<ProfileLinkPhoneSave>(_onLinkPhoneSave, transformer: droppable());
    on<ProfileSendLinkPhoneSms>(_onSendLinkPhoneSms, transformer: droppable());
    on<ProfileLinkPhoneCodeSent>(_onLinkPhoneCodeSent);
    on<ProfileLinkPhoneFailed>(_onLinkPhoneFailed);
    on<ProfileConfirmLinkPhoneSms>(
      _onConfirmLinkPhoneSms,
      transformer: droppable(),
    );
  }

  final ProfileRepository _profileRepository;
  final WalletRepository _walletRepository;

  Future<void> run(ProfileEvent event) {
    add(event);
    return event.completer.future;
  }

  Future<void> _onLoad(ProfileLoad event, Emitter<ProfileState> emit) async {
    try {
      await _loadProfile(emit);
    } finally {
      _finish(event);
    }
  }

  Future<void> _onRefreshCiervoId(
    ProfileRefreshCiervoId event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      final result = await _walletRepository.myCiervoId();
      if (isClosed || emit.isDone) return;
      result.when(
        success: (identity) =>
            emit(state.copyWith(ciervoUserCode: identity.ciervoUserCode)),
        failure: (error) =>
            emit(state.copyWith(errorMessage: UserErrorMessage.from(error))),
      );
    } finally {
      _finish(event);
    }
  }

  Future<void> _onUpdate(
    ProfileUpdate event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      emit(state.copyWith(status: ProfileStatus.saving, clearError: true));
      final result = await _profileRepository.updateMe(
        firstName: event.firstName,
        lastName: event.lastName,
        email: event.email,
        phone: event.phone ?? state.profile?.phone ?? '',
        username: event.username,
      );
      if (isClosed || emit.isDone) return;

      result.when(
        success: (profile) => emit(
          ProfileState(
            status: ProfileStatus.saved,
            profile: profile,
            ciervoUserCode: state.ciervoUserCode ?? profile.ciervoUserCode,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: ProfileStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      _finish(event);
    }
  }

  Future<void> _onUploadPhoto(
    ProfileUploadPhoto event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      final current = state.profile;
      if (current == null) return;
      emit(
        state.copyWith(status: ProfileStatus.uploadingPhoto, clearError: true),
      );
      final result = await _profileRepository.uploadPhoto(
        path: event.path,
        fileName: event.fileName,
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (upload) {
          final photoRef = upload.imageUrl ?? upload.photoUrl ?? upload.mediaId;
          emit(
            state.copyWith(
              status: ProfileStatus.loaded,
              profile: current.copyWith(
                photoUrl: photoRef,
                imageUrl: upload.imageUrl ?? upload.photoUrl,
                storagePath: upload.storagePath,
                photoUpdatedAt: upload.photoUpdatedAt ?? DateTime.now(),
              ),
            ),
          );
        },
        failure: (error) => emit(
          state.copyWith(
            status: ProfileStatus.loaded,
            profile: current,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      _finish(event);
    }
  }

  Future<void> _onVerifyEmailWithCode(
    ProfileVerifyEmailWithCode event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      final email = (event.email ?? state.profile?.email)?.trim();
      if (email == null || email.isEmpty) {
        emit(
          state.copyWith(
            errorMessage: 'No encontramos un correo en tu perfil.',
          ),
        );
        return;
      }
      emit(state.copyWith(status: ProfileStatus.loading, clearError: true));
      final auth = getIt<AuthRepository>();
      final result = await auth.verifyEmailCode(email: email, code: event.code);
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          await _syncFirebaseVerificationIfAvailable(emit);
          if (isClosed || emit.isDone) return;
          await _loadProfile(emit);
        case Failure(:final error):
          emit(
            state.copyWith(
              status: ProfileStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _onOpenEmailVerification(
    ProfileOpenEmailVerification event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      final email = state.profile?.email.trim();
      if (email == null || email.isEmpty) {
        emit(
          state.copyWith(
            errorMessage: 'Agrega un correo en tu perfil antes de verificar.',
          ),
        );
        return;
      }
      emit(state.copyWith(clearError: true));
    } finally {
      _finish(event);
    }
  }

  Future<void> _onSyncFirebaseVerification(
    ProfileSyncFirebaseVerification event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      await _syncFirebaseVerificationIfAvailable(emit);
    } finally {
      _finish(event);
    }
  }

  Future<void> _onSendEmailCode(
    ProfileSendEmailCode event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          emailCodeBusy: true,
          emailActionSuccess: false,
          clearEmailAction: true,
        ),
      );
      final result = await getIt<AuthRepository>().sendEmailVerificationCode(
        event.email,
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (_) => emit(
          state.copyWith(
            emailCodeBusy: false,
            emailCodeSent: true,
            emailActionSuccess: true,
            emailActionMessage:
                'Te enviamos un código a ${event.email}. Revisa tu bandeja.',
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            emailCodeBusy: false,
            emailActionSuccess: false,
            emailActionMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      _finish(event);
    }
  }

  Future<void> _onConfirmPhone(
    ProfileConfirmPhone event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          phoneConfirmBusy: true,
          phoneConfirmSuccess: false,
          clearPhoneConfirm: true,
        ),
      );
      final firebase = getIt<FirebaseAuthService>();
      if (!firebase.isSignedIn) {
        emit(
          state.copyWith(
            phoneConfirmBusy: false,
            phoneConfirmSuccess: false,
            phoneConfirmMessage:
                'Inicia sesión con tu número para confirmar la verificación.',
          ),
        );
        return;
      }
      final token = await firebase.freshIdToken();
      if (isClosed || emit.isDone) return;
      final result = await getIt<AuthRepository>().firebaseSyncVerification(
        firebaseIdToken: token,
      );
      if (isClosed || emit.isDone) return;
      var failed = false;
      result.when(
        success: (_) {},
        failure: (error) {
          failed = true;
          emit(
            state.copyWith(
              phoneConfirmBusy: false,
              phoneConfirmSuccess: false,
              phoneConfirmMessage: UserErrorMessage.from(error),
            ),
          );
        },
      );
      if (failed || isClosed || emit.isDone) return;
      await _loadProfile(emit);
      if (isClosed || emit.isDone) return;
      final verified = state.profile?.phoneVerified == true;
      emit(
        state.copyWith(
          phoneConfirmBusy: false,
          phoneConfirmSuccess: verified,
          phoneConfirmMessage: verified
              ? null
              : 'Aún no pudimos confirmar el teléfono. Cierra sesión, vuelve a entrar con SMS e intenta de nuevo.',
        ),
      );
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          phoneConfirmBusy: false,
          phoneConfirmSuccess: false,
          phoneConfirmMessage: UserErrorMessage.from(error),
        ),
      );
    } finally {
      _finish(event);
    }
  }

  Future<void> _onLinkPhoneSave(
    ProfileLinkPhoneSave event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          linkPhoneBusy: true,
          linkPhoneSaved: false,
          clearLinkPhoneError: true,
        ),
      );
      final result = await _profileRepository.linkPhone(
        phone: event.phone,
        countryCode: event.countryCode,
        firebaseIdToken: event.firebaseIdToken,
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (_) => emit(
          state.copyWith(linkPhoneBusy: false, linkPhoneSaved: true),
        ),
        failure: (error) => emit(
          state.copyWith(
            linkPhoneBusy: false,
            linkPhoneError: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      _finish(event);
    }
  }

  Future<void> _onSendLinkPhoneSms(
    ProfileSendLinkPhoneSms event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          linkPhoneBusy: true,
          linkPhoneSaved: false,
          clearLinkPhoneError: true,
          clearLinkPhoneVerificationId: true,
        ),
      );
      final firebase = getIt<FirebaseAuthService>();
      await firebase.verifyPhoneNumber(
        phoneNumber: event.phone,
        onCodeSent: (verificationId, _) {
          if (isClosed) return;
          add(ProfileLinkPhoneCodeSent(verificationId));
        },
        onCompleted: (credential) async {
          try {
            final user = firebase.currentUser;
            if (user != null) {
              try {
                await user.linkWithCredential(credential);
              } catch (_) {}
            }
            final token = await firebase.freshIdToken();
            if (isClosed) return;
            add(
              ProfileLinkPhoneSave(
                phone: event.phone,
                countryCode: event.countryCode,
                firebaseIdToken: token,
              ),
            );
          } catch (error) {
            if (isClosed) return;
            add(ProfileLinkPhoneFailed(UserErrorMessage.from(error)));
          }
        },
        onFailed: (error) {
          if (isClosed) return;
          add(ProfileLinkPhoneFailed(UserErrorMessage.from(error)));
        },
      );
      if (isClosed || emit.isDone) return;
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          linkPhoneBusy: false,
          linkPhoneError: UserErrorMessage.from(error),
        ),
      );
    } finally {
      _finish(event);
    }
  }

  void _onLinkPhoneCodeSent(
    ProfileLinkPhoneCodeSent event,
    Emitter<ProfileState> emit,
  ) {
    emit(
      state.copyWith(
        linkPhoneBusy: false,
        linkPhoneVerificationId: event.verificationId,
      ),
    );
    _finish(event);
  }

  void _onLinkPhoneFailed(
    ProfileLinkPhoneFailed event,
    Emitter<ProfileState> emit,
  ) {
    emit(
      state.copyWith(linkPhoneBusy: false, linkPhoneError: event.message),
    );
    _finish(event);
  }

  Future<void> _onConfirmLinkPhoneSms(
    ProfileConfirmLinkPhoneSms event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          linkPhoneBusy: true,
          linkPhoneSaved: false,
          clearLinkPhoneError: true,
        ),
      );
      final firebase = getIt<FirebaseAuthService>();
      await firebase.linkPhoneCredential(
        verificationId: event.verificationId,
        smsCode: event.smsCode,
      );
      if (isClosed || emit.isDone) return;
      final token = await firebase.freshIdToken();
      if (isClosed || emit.isDone) return;
      final result = await _profileRepository.linkPhone(
        phone: event.phone,
        countryCode: event.countryCode,
        firebaseIdToken: token,
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (_) => emit(
          state.copyWith(linkPhoneBusy: false, linkPhoneSaved: true),
        ),
        failure: (error) => emit(
          state.copyWith(
            linkPhoneBusy: false,
            linkPhoneError: UserErrorMessage.from(error),
          ),
        ),
      );
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          linkPhoneBusy: false,
          linkPhoneError: UserErrorMessage.from(error),
        ),
      );
    } finally {
      _finish(event);
    }
  }

  Future<void> _loadProfile(Emitter<ProfileState> emit) async {
    emit(state.copyWith(status: ProfileStatus.loading, clearError: true));
    final results = await Future.wait([
      _profileRepository.getMe(),
      _walletRepository.myCiervoId(),
    ]);
    if (isClosed || emit.isDone) return;
    final profileResult = results[0] as Result<UserProfile>;
    final ciervoIdResult = results[1] as Result<CiervoWalletIdentity>;

    profileResult.when(
      success: (profile) {
        if (isClosed || emit.isDone) return;
        final code = _resolveCiervoCode(profile.ciervoUserCode, ciervoIdResult);
        final previousPhoto = state.profile?.photoUrl?.trim();
        final incomingPhoto = profile.photoUrl?.trim();
        final mergedProfile =
            (incomingPhoto != null && incomingPhoto.isNotEmpty)
            ? profile
            : (previousPhoto != null && previousPhoto.isNotEmpty)
            ? profile.copyWith(photoUrl: previousPhoto)
            : profile;
        emit(
          ProfileState(
            status: ProfileStatus.loaded,
            profile: mergedProfile,
            ciervoUserCode: code,
          ),
        );
      },
      failure: (error) {
        if (isClosed || emit.isDone) return;
        // El CIERVO ID del wallet puede existir aunque falle /users/me.
        // No marcar "loaded" sin perfil: oculta el error real.
        emit(
          ProfileState(
            status: ProfileStatus.failure,
            profile: null,
            ciervoUserCode: _codeFromWalletOnly(ciervoIdResult),
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  String? _resolveCiervoCode(
    String? profileCode,
    Result<CiervoWalletIdentity> walletResult,
  ) {
    final fromProfile = profileCode?.trim();
    if (fromProfile != null && fromProfile.isNotEmpty) return fromProfile;
    return _codeFromWalletOnly(walletResult);
  }

  String? _codeFromWalletOnly(Result<CiervoWalletIdentity> walletResult) {
    return walletResult.when(
      success: (identity) {
        final code = identity.ciervoUserCode.trim();
        return code.isEmpty ? null : code;
      },
      failure: (_) => null,
    );
  }

  Future<void> _syncFirebaseVerificationIfAvailable(
    Emitter<ProfileState> emit,
  ) async {
    final firebase = getIt<FirebaseAuthService>();
    final auth = getIt<AuthRepository>();
    if (!firebase.isSignedIn) return;
    try {
      if (!firebase.isEmailVerified) {
        await firebase.sendEmailVerification();
        if (isClosed || emit.isDone) return;
      }
      await firebase.reloadUser();
      if (isClosed || emit.isDone) return;
      final token = await firebase.freshIdToken();
      if (isClosed || emit.isDone) return;
      final result = await auth.firebaseSyncVerification(
        firebaseIdToken: token,
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (sync) {
          if (isClosed || emit.isDone) return;
          final current = state.profile;
          if (current != null) {
            emit(
              state.copyWith(
                status: ProfileStatus.loaded,
                profile: current.copyWith(
                  emailVerified: sync.emailVerified || current.emailVerified,
                  phoneVerified: sync.phoneVerified || current.phoneVerified,
                  countryCode: sync.countryCode ?? current.countryCode,
                ),
                clearError: true,
              ),
            );
          }
        },
        failure: (_) {},
      );
    } catch (_) {}
  }

  void _finish(ProfileEvent event) {
    if (!event.completer.isCompleted) event.completer.complete();
  }
}
