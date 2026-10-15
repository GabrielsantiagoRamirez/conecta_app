import 'package:flutter/foundation.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/kids/selected_kid_context.dart';
import '../../../../core/notifications/ciervo_push_service.dart';
import '../../../../core/result/result.dart';
import '../../../../core/session/auth_token_claims.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/firebase/firebase_auth_service.dart';
import '../../../../features/promotions/data/promotions_repository.dart';
import '../../../../features/safety/data/services/safety_filter_cache.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../dtos/account_lookup_dto.dart';
import '../dtos/firebase_auth_dtos.dart';
import '../dtos/login_request_dto.dart';
import '../dtos/register_request_dto.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required AuthRemoteDataSource remoteDataSource,
    required SessionManager sessionManager,
    FirebaseAuthService? firebaseAuthService,
  }) : _remoteDataSource = remoteDataSource,
       _sessionManager = sessionManager,
       _firebaseAuthService = firebaseAuthService;

  final AuthRemoteDataSource _remoteDataSource;
  final SessionManager _sessionManager;
  final FirebaseAuthService? _firebaseAuthService;

  @override
  Future<Result<AuthSession>> login({
    required String email,
    required String password,
  }) async {
    try {
      final dto = await _remoteDataSource.login(
        LoginRequestDto(email: email, password: password),
      );
      final session = dto.toDomain();
      _logAuthDecision(session.tokens.accessToken);
      await _sessionManager.saveTokens(session.tokens);
      return Success(session);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> logout() async {
    try {
      final refreshToken = await _sessionManager.refreshToken();
      if (refreshToken != null) {
        await _remoteDataSource.logout(refreshToken);
      }
    } catch (_) {
      // Local session must be cleared even if the server-side logout fails.
    }
    final hasSession = await _sessionManager.accessToken() != null;
    if (hasSession) {
      try {
        await getIt<CiervoPushService>().unregisterAllTokens();
      } catch (_) {}
    }
    getIt<SelectedKidContext>().clear();
    await _clearLocalUserState();
    try {
      await _firebaseAuthService?.signOut();
    } catch (_) {}
    await _sessionManager.clear();
    return const Success<void>(null);
  }

  /// Limpia JWT local sin llamar APIs que requieren sesión (p. ej. migración Firebase).
  @override
  Future<void> clearLocalSession() async {
    getIt<SelectedKidContext>().clear();
    await _clearLocalUserState();
    await _sessionManager.clear();
  }

  /// Borra caches y estado local que no deben cruzarse entre cuentas.
  Future<void> _clearLocalUserState() async {
    try {
      getIt<SafetyFilterCache>().clear();
    } catch (_) {}
    try {
      await getIt<PromotionsRepository>().clearLocalState();
    } catch (_) {    }
  }

  @override
  Future<Result<AuthSession>> register({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
    required String identityDocument,
    required String documentType,
    required String countryCode,
  }) async {
    try {
      await _remoteDataSource.register(
        RegisterRequestDto(
          firstName: firstName,
          lastName: lastName,
          email: email,
          phone: phone,
          password: password,
          identityDocument: identityDocument,
          documentType: documentType,
          countryCode: countryCode,
        ),
      );
      final dto = await _remoteDataSource.login(
        LoginRequestDto(email: email, password: password),
      );
      final session = dto.toDomain();
      _logAuthDecision(session.tokens.accessToken);
      await _sessionManager.saveTokens(session.tokens);
      return Success(session);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<GoogleContinueResult>> continueWithGoogle({
    required String firebaseIdToken,
    String? countryCode,
  }) async {
    try {
      final result = await _remoteDataSource.firebaseGoogle(
        firebaseIdToken: firebaseIdToken,
        countryCode: countryCode,
      );
      final session = result.session;
      if (session != null) {
        final domain = session.toDomain();
        _logAuthDecision(domain.tokens.accessToken);
        await _sessionManager.saveTokens(domain.tokens);
      }
      return Success(result);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<AuthSession>> firebaseLogin({
    required String firebaseIdToken,
    String? phone,
    String? email,
    String? countryCode,
  }) async {
    try {
      final dto = await _remoteDataSource.firebaseLogin(
        firebaseIdToken: firebaseIdToken,
        phone: phone,
        email: email,
        countryCode: countryCode,
      );
      final session = dto.toDomain();
      _logAuthDecision(session.tokens.accessToken);
      await _sessionManager.saveTokens(session.tokens);
      return Success(session);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<AuthSession>> firebaseRegister({
    required String firebaseIdToken,
    required Map<String, dynamic> profile,
  }) async {
    try {
      final dto = await _remoteDataSource.firebaseRegister(
        firebaseIdToken: firebaseIdToken,
        profile: profile,
      );
      final session = dto.toDomain();
      _logAuthDecision(session.tokens.accessToken);
      await _sessionManager.saveTokens(session.tokens);
      return Success(session);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<FirebaseCheckUserResult>> firebaseCheckUser({
    required String firebaseIdToken,
    String? phone,
    String? email,
    String? countryCode,
  }) async {
    try {
      return Success(
        await _remoteDataSource.firebaseCheckUser(
          firebaseIdToken: firebaseIdToken,
          phone: phone,
          email: email,
          countryCode: countryCode,
        ),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<VerificationSyncResult>> firebaseSyncVerification({
    required String firebaseIdToken,
    String? phone,
    String? email,
    String? countryCode,
  }) async {
    try {
      return Success(
        await _remoteDataSource.firebaseSyncVerification(
          firebaseIdToken: firebaseIdToken,
          phone: phone,
          email: email,
          countryCode: countryCode,
        ),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<AccountLookupResult>> lookupAccount({
    String? email,
    String? phone,
    String? countryCode,
  }) async {
    try {
      return Success(
        await _remoteDataSource.lookupAccount(
          email: email,
          phone: phone,
          countryCode: countryCode,
        ),
      );
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<String?>> validateLegacyCredentials({
    required String email,
    required String password,
  }) async {
    try {
      final dto = await _remoteDataSource.login(
        LoginRequestDto(email: email, password: password),
      );
      final phone = dto.phone?.replaceAll(RegExp(r'\D'), '');
      return Success(phone != null && phone.isNotEmpty ? phone : null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> sendEmailVerificationCode(String email) async {
    try {
      await _remoteDataSource.sendEmailVerificationCode(email);
      return const Success(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    try {
      await _remoteDataSource.verifyEmailCode(email: email, code: code);
      return const Success(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> requestPasswordRecovery(String email) async {
    try {
      await _remoteDataSource.requestPasswordRecovery(email);
      return const Success(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  @override
  Future<Result<void>> recoverPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _remoteDataSource.recoverPassword(
        email: email,
        code: code,
        newPassword: newPassword,
      );
      return const Success(null);
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  void _logAuthDecision(String accessToken) {
    final claims = AuthTokenClaims.fromJwt(accessToken);
    if (kDebugMode) {
      debugPrint('[AUTH] JWT recibido len=${accessToken.length}');
      debugPrint('[AUTH] accountKind: ${claims.accountKind}');
      debugPrint('[AUTH] role: ${claims.role}');
      debugPrint('[AUTH] businessRoleId: ${claims.businessRoleId}');
    }
  }
}
