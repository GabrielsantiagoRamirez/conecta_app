import 'auth_session_dto.dart';

class GoogleAccountPrefill {
  const GoogleAccountPrefill({
    required this.name,
    required this.lastname,
    required this.email,
    this.photoUrl,
  });

  factory GoogleAccountPrefill.fromJson(Map<String, dynamic> json) {
    return GoogleAccountPrefill(
      name: json['name']?.toString() ?? '',
      lastname: json['lastname']?.toString() ?? json['lastName']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      photoUrl: json['photoUrl']?.toString(),
    );
  }

  final String name;
  final String lastname;
  final String email;
  final String? photoUrl;
}

class GoogleContinueResult {
  const GoogleContinueResult.login(this.session)
    : prefill = null,
      errorCode = null,
      message = null,
      field = null;

  const GoogleContinueResult.register(this.prefill)
    : session = null,
      errorCode = 'USER_NOT_REGISTERED',
      message = null,
      field = 'register';

  const GoogleContinueResult.failure({
    required this.message,
    this.errorCode,
    this.field,
  }) : session = null,
       prefill = null;

  factory GoogleContinueResult.fromEnvelope(Map<String, dynamic> envelope) {
    final errorCode = envelope['errorCode']?.toString();
    final message = envelope['msg']?.toString();
    final field = envelope['field']?.toString();
    final rawValue = envelope['value'];
    final value = rawValue is Map
        ? Map<String, dynamic>.from(rawValue)
        : const <String, dynamic>{};
    final nextAction = value['nextAction']?.toString();
    final auth = value['auth'];
    if (nextAction == 'login' && auth is Map) {
      return GoogleContinueResult.login(
        AuthSessionDto.fromJson(Map<String, dynamic>.from(auth)),
      );
    }
    if (nextAction == 'register' || errorCode == 'USER_NOT_REGISTERED') {
      final rawPrefill = value['prefill'];
      final prefill = rawPrefill is Map
          ? GoogleAccountPrefill.fromJson(Map<String, dynamic>.from(rawPrefill))
          : GoogleAccountPrefill.fromJson(value);
      return GoogleContinueResult.register(prefill);
    }
    return GoogleContinueResult.failure(
      message: (message == null || message.trim().isEmpty)
          ? 'No pudimos continuar con Google.'
          : message,
      errorCode: errorCode,
      field: field,
    );
  }

  final AuthSessionDto? session;
  final GoogleAccountPrefill? prefill;
  final String? errorCode;
  final String? message;
  final String? field;

  bool get isLogin => session != null;
  bool get needsRegister => prefill != null;
}

class FirebaseCheckUserResult {
  const FirebaseCheckUserResult({
    required this.exists,
    this.userId,
    this.firebaseUid,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.countryCode,
    this.phone,
    this.email,
    this.authProvider,
    this.hasFirebaseUid = false,
    this.requiresFirebaseLink = false,
    this.suggestedFlow = 'register',
  });

  factory FirebaseCheckUserResult.fromJson(Map<String, dynamic> json) {
    return FirebaseCheckUserResult(
      exists: json['exists'] == true || json['userExists'] == true,
      userId: json['userId'] is int
          ? json['userId'] as int
          : int.tryParse('${json['userId'] ?? ''}'),
      firebaseUid: json['firebaseUid']?.toString(),
      emailVerified: json['emailVerified'] == true,
      phoneVerified: json['phoneVerified'] == true,
      countryCode: json['countryCode']?.toString(),
      phone: json['phone']?.toString(),
      email: json['email']?.toString(),
      authProvider: json['authProvider']?.toString(),
      hasFirebaseUid: json['hasFirebaseUid'] == true,
      requiresFirebaseLink: json['requiresFirebaseLink'] == true,
      suggestedFlow: json['suggestedFlow']?.toString() ?? 'register',
    );
  }

  final bool exists;
  final int? userId;
  final String? firebaseUid;
  final bool emailVerified;
  final bool phoneVerified;
  final String? countryCode;
  final String? phone;
  final String? email;
  final String? authProvider;
  final bool hasFirebaseUid;
  final bool requiresFirebaseLink;
  final String suggestedFlow;

  bool get shouldUseFirebaseLogin => exists || requiresFirebaseLink;
}

class VerificationSyncResult {
  const VerificationSyncResult({
    required this.userId,
    required this.emailVerified,
    required this.phoneVerified,
    this.countryCode,
    this.phone,
    this.email,
    this.emailVerifiedAt,
    this.phoneVerifiedAt,
  });

  factory VerificationSyncResult.fromJson(Map<String, dynamic> json) {
    return VerificationSyncResult(
      userId: json['userId'] is int
          ? json['userId'] as int
          : int.tryParse('${json['userId'] ?? ''}') ?? 0,
      emailVerified: json['emailVerified'] == true,
      phoneVerified: json['phoneVerified'] == true,
      countryCode: json['countryCode']?.toString(),
      phone: json['phone']?.toString(),
      email: json['email']?.toString(),
      emailVerifiedAt: DateTime.tryParse('${json['emailVerifiedAt'] ?? ''}'),
      phoneVerifiedAt: DateTime.tryParse('${json['phoneVerifiedAt'] ?? ''}'),
    );
  }

  final int userId;
  final bool emailVerified;
  final bool phoneVerified;
  final String? countryCode;
  final String? phone;
  final String? email;
  final DateTime? emailVerifiedAt;
  final DateTime? phoneVerifiedAt;
}
