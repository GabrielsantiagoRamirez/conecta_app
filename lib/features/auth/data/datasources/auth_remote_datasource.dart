import 'package:dio/dio.dart';

import '../../../../core/network/api_response_unwrapper.dart';
import '../../../../core/network/network_client.dart';
import '../dtos/account_lookup_dto.dart';
import '../dtos/auth_session_dto.dart';
import '../dtos/firebase_auth_dtos.dart';
import '../dtos/login_request_dto.dart';
import '../dtos/register_request_dto.dart';

abstract interface class AuthRemoteDataSource {
  Future<AuthSessionDto> login(LoginRequestDto request);

  Future<GoogleContinueResult> firebaseGoogle({
    required String firebaseIdToken,
    String? countryCode,
  });

  Future<void> register(RegisterRequestDto request);

  Future<void> logout(String refreshToken);

  Future<FirebaseCheckUserResult> firebaseCheckUser({
    required String firebaseIdToken,
    String? phone,
    String? email,
    String? countryCode,
  });

  Future<AuthSessionDto> firebaseLogin({
    required String firebaseIdToken,
    String? phone,
    String? email,
    String? countryCode,
  });

  Future<AuthSessionDto> firebaseRegister({
    required String firebaseIdToken,
    required Map<String, dynamic> profile,
  });

  Future<VerificationSyncResult> firebaseSyncVerification({
    required String firebaseIdToken,
    String? phone,
    String? email,
    String? countryCode,
  });

  Future<AccountLookupResult> lookupAccount({
    String? email,
    String? phone,
    String? countryCode,
  });

  Future<void> sendEmailVerificationCode(String email);

  Future<void> verifyEmailCode({required String email, required String code});

  Future<void> requestPasswordRecovery(String email);

  Future<void> recoverPassword({
    required String email,
    required String code,
    required String newPassword,
  });
}

Map<String, dynamic> _firebaseContactPayload({
  String? phone,
  String? email,
  String? countryCode,
}) {
  final data = <String, dynamic>{};
  final phoneText = phone?.trim();
  final emailText = email?.trim();
  final country = countryCode?.trim().toUpperCase();

  if (phoneText != null && phoneText.isNotEmpty) {
    if (phoneText.startsWith('+')) {
      // Igual que documentación backend: E.164 sin countryCode extra.
      data['phone'] = phoneText;
    } else {
      final national = phoneText.replaceAll(RegExp(r'\D'), '');
      data['phone'] = national;
      if (country != null && country.isNotEmpty) {
        data['countryCode'] = country;
      }
    }
  }

  if (emailText != null && emailText.isNotEmpty) {
    data['email'] = emailText;
  }

  return data;
}

class DioAuthRemoteDataSource implements AuthRemoteDataSource {
  const DioAuthRemoteDataSource(this._client);

  final NetworkClient _client;

  @override
  Future<AuthSessionDto> login(LoginRequestDto request) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/user/login',
      data: request.toJson(),
      options: Options(extra: const {'skipAuth': true}),
    );
    return AuthSessionDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<void> logout(String refreshToken) async {
    await _client.dio.post<void>(
      '/api/auth/logout',
      data: {'refreshToken': refreshToken},
      options: Options(extra: const {'skipAuth': true}),
    );
  }

  @override
  Future<void> register(RegisterRequestDto request) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/user/register',
      data: request.toJson(),
      options: Options(extra: const {'skipAuth': true}),
    );
    unwrapApiResponse(response.data);
  }

  @override
  Future<FirebaseCheckUserResult> firebaseCheckUser({
    required String firebaseIdToken,
    String? phone,
    String? email,
    String? countryCode,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/firebase/check-user',
      data: {
        'firebaseIdToken': firebaseIdToken,
        ..._firebaseContactPayload(
          phone: phone,
          email: email,
          countryCode: countryCode,
        ),
      },
      options: Options(extra: const {'skipAuth': true}),
    );
    return FirebaseCheckUserResult.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<GoogleContinueResult> firebaseGoogle({
    required String firebaseIdToken,
    String? countryCode,
  }) async {
    try {
      final response = await _client.dio.post<dynamic>(
        '/api/auth/firebase/google',
        data: {
          'firebaseIdToken': firebaseIdToken,
          'countryCode': countryCode,
        },
        options: Options(extra: const {'skipAuth': true}),
      );
      final data = response.data;
      if (data is Map) {
        return GoogleContinueResult.fromEnvelope(Map<String, dynamic>.from(data));
      }
    } on DioException catch (error) {
      final data = error.response?.data;
      if (data is Map) {
        return GoogleContinueResult.fromEnvelope(Map<String, dynamic>.from(data));
      }
      rethrow;
    }
    throw const FormatException('Respuesta de Google vacía.');
  }

  @override
  Future<AuthSessionDto> firebaseLogin({
    required String firebaseIdToken,
    String? phone,
    String? email,
    String? countryCode,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/firebase/login',
      data: {
        'firebaseIdToken': firebaseIdToken,
        ..._firebaseContactPayload(
          phone: phone,
          email: email,
          countryCode: countryCode,
        ),
      },
      options: Options(extra: const {'skipAuth': true}),
    );
    return AuthSessionDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<AuthSessionDto> firebaseRegister({
    required String firebaseIdToken,
    required Map<String, dynamic> profile,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/firebase/register',
      data: {'firebaseIdToken': firebaseIdToken, ...profile},
      options: Options(extra: const {'skipAuth': true}),
    );
    return AuthSessionDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<VerificationSyncResult> firebaseSyncVerification({
    required String firebaseIdToken,
    String? phone,
    String? email,
    String? countryCode,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/firebase/sync-verification',
      data: {
        'firebaseIdToken': firebaseIdToken,
        ..._firebaseContactPayload(
          phone: phone,
          email: email,
          countryCode: countryCode,
        ),
      },
      options: Options(extra: const {'skipAuth': true}),
    );
    return VerificationSyncResult.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<AccountLookupResult> lookupAccount({
    String? email,
    String? phone,
    String? countryCode,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/account-lookup',
      data: _firebaseContactPayload(
        email: email,
        phone: phone,
        countryCode: countryCode,
      ),
      options: Options(extra: const {'skipAuth': true}),
    );
    return AccountLookupResult.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<void> sendEmailVerificationCode(String email) async {
    final trimmed = email.trim();
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/send-verification-code',
      data: {'user': trimmed, 'email': trimmed},
      options: Options(extra: const {'skipAuth': true}),
    );
    unwrapApiResponse(response.data);
  }

  @override
  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    final trimmedEmail = email.trim();
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/verify-code',
      data: {'user': trimmedEmail, 'email': trimmedEmail, 'code': code.trim()},
      options: Options(extra: const {'skipAuth': true}),
    );
    unwrapApiResponse(response.data);
  }

  @override
  Future<void> requestPasswordRecovery(String email) async {
    final trimmed = email.trim();
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/request-password-recovery',
      data: {'email': trimmed},
      options: Options(extra: const {'skipAuth': true}),
    );
    unwrapApiResponse(response.data);
  }

  @override
  Future<void> recoverPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final trimmedEmail = email.trim();
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/auth/recover-password',
      data: {
        'user': trimmedEmail,
        'code': code.trim(),
        'newPassword': newPassword,
      },
      options: Options(extra: const {'skipAuth': true}),
    );
    unwrapApiResponse(response.data);
  }
}
