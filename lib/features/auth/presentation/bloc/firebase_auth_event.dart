import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../../data/dtos/account_lookup_dto.dart';

sealed class FirebaseAuthEvent {
  const FirebaseAuthEvent();
}

sealed class FirebaseAuthResultEvent<T> extends FirebaseAuthEvent {
  final Completer<T> _result = Completer<T>();

  Future<T> get result => _result.future;

  void complete(T value) {
    if (!_result.isCompleted) _result.complete(value);
  }

  void completeError(Object error, [StackTrace? stackTrace]) {
    if (!_result.isCompleted) {
      _result.completeError(error, stackTrace);
    }
  }
}

final class FirebaseAuthCaptureLocationRequested extends FirebaseAuthEvent {
  const FirebaseAuthCaptureLocationRequested();
}

final class FirebaseAuthClearTransientErrorsRequested
    extends FirebaseAuthEvent {
  const FirebaseAuthClearTransientErrorsRequested();
}

final class FirebaseAuthSendPhoneCodeRequested extends FirebaseAuthEvent {
  const FirebaseAuthSendPhoneCodeRequested({
    required this.countryCode,
    required this.nationalNumber,
    this.resend = false,
    this.lookup,
  });

  final String countryCode;
  final String nationalNumber;
  final bool resend;
  final AccountLookupResult? lookup;
}

final class FirebaseAuthConfirmPhoneCodeRequested extends FirebaseAuthEvent {
  const FirebaseAuthConfirmPhoneCodeRequested(this.smsCode);

  final String smsCode;
}

final class FirebaseAuthGoogleRequested extends FirebaseAuthEvent {
  const FirebaseAuthGoogleRequested();
}

final class FirebaseAuthCompleteExternalProfileRequested
    extends FirebaseAuthResultEvent<bool> {
  FirebaseAuthCompleteExternalProfileRequested({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.countryCode,
    required this.identityDocument,
    required this.documentType,
    this.phone,
    this.city,
    this.region,
    this.department,
    this.province,
    this.cityCode,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String countryCode;
  final String identityDocument;
  final String documentType;
  final String? phone;
  final String? city;
  final String? region;
  final String? department;
  final String? province;
  final String? cityCode;
}

final class FirebaseAuthLoginExistingRequested
    extends FirebaseAuthResultEvent<bool> {
  FirebaseAuthLoginExistingRequested({this.email});

  final String? email;
}

final class FirebaseAuthRegisterProfileRequested
    extends FirebaseAuthResultEvent<bool> {
  FirebaseAuthRegisterProfileRequested({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.identityDocument,
    required this.documentType,
    this.city,
    this.department,
    this.region,
    this.province,
    this.cityCode,
    this.password,
    this.contactPhoneNational,
    this.contactCountryCode,
    this.skipEmailLink = false,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String identityDocument;
  final String documentType;
  final String? city;
  final String? department;
  final String? region;
  final String? province;
  final String? cityCode;
  final String? password;
  final String? contactPhoneNational;
  final String? contactCountryCode;
  final bool skipEmailLink;
}

final class FirebaseAuthRegisterWithEmailAccountRequested
    extends FirebaseAuthResultEvent<bool> {
  FirebaseAuthRegisterWithEmailAccountRequested({
    required this.email,
    required this.password,
    required this.firstName,
    required this.lastName,
    required this.countryCode,
    required this.identityDocument,
    required this.documentType,
    this.city,
    this.department,
    this.region,
    this.province,
    this.cityCode,
  });

  final String email;
  final String password;
  final String firstName;
  final String lastName;
  final String countryCode;
  final String identityDocument;
  final String documentType;
  final String? city;
  final String? department;
  final String? region;
  final String? province;
  final String? cityCode;
}

final class FirebaseAuthMigrateLegacyEmailWithPasswordRequested
    extends FirebaseAuthResultEvent<bool> {
  FirebaseAuthMigrateLegacyEmailWithPasswordRequested({
    required this.email,
    required this.password,
  });

  final String email;
  final String password;
}

final class FirebaseAuthCompleteLegacyEmailMigrationRequested
    extends FirebaseAuthResultEvent<bool> {
  FirebaseAuthCompleteLegacyEmailMigrationRequested({
    required this.email,
    required this.password,
  });

  final String email;
  final String password;
}

final class FirebaseAuthLoginWithEmailRequested
    extends FirebaseAuthResultEvent<bool> {
  FirebaseAuthLoginWithEmailRequested({
    required this.email,
    required this.password,
    this.emitFailure = true,
  });

  final String email;
  final String password;
  final bool emitFailure;
}

final class FirebaseAuthSyncVerificationRequested
    extends FirebaseAuthResultEvent<bool> {
  FirebaseAuthSyncVerificationRequested({this.email});

  final String? email;
}

final class FirebaseAuthRestartPhoneFlowRequested extends FirebaseAuthEvent {
  const FirebaseAuthRestartPhoneFlowRequested();
}

final class FirebaseAuthRestorePendingPhoneRegistrationRequested
    extends FirebaseAuthEvent {
  const FirebaseAuthRestorePendingPhoneRegistrationRequested({
    required this.phoneNational,
    required this.phoneE164,
    required this.countryCode,
  });

  final String phoneNational;
  final String phoneE164;
  final String countryCode;
}

final class FirebaseAuthResendPhoneCodeRequested extends FirebaseAuthEvent {
  const FirebaseAuthResendPhoneCodeRequested();
}

final class FirebaseAuthResendEmailVerificationRequested
    extends FirebaseAuthResultEvent<bool> {
  FirebaseAuthResendEmailVerificationRequested();
}

final class FirebaseAuthMarkEmailVerificationSentRequested
    extends FirebaseAuthEvent {
  const FirebaseAuthMarkEmailVerificationSentRequested();
}

final class FirebaseAuthResendEmailVerificationWithFeedbackRequested
    extends FirebaseAuthResultEvent<({bool success, String? errorMessage})> {
  FirebaseAuthResendEmailVerificationWithFeedbackRequested();
}

final class FirebaseAuthRequestPasswordRecoveryRequested
    extends FirebaseAuthResultEvent<({bool success, String message})> {
  FirebaseAuthRequestPasswordRecoveryRequested(this.email);

  final String email;
}

final class FirebaseAuthRecoverPasswordRequested
    extends FirebaseAuthResultEvent<({bool success, String message})> {
  FirebaseAuthRecoverPasswordRequested({
    required this.email,
    required this.code,
    required this.newPassword,
  });

  final String email;
  final String code;
  final String newPassword;
}

/// Fired when Firebase delivers the SMS verification id. Not a UI action.
final class FirebaseAuthPhoneCodeDelivered extends FirebaseAuthEvent {
  const FirebaseAuthPhoneCodeDelivered({
    required this.verificationId,
    required this.resendToken,
  });

  final String verificationId;
  final int? resendToken;
}

/// Fired when Firebase auto-completes phone auth. Not a UI action.
final class FirebaseAuthPhoneCredentialReceived extends FirebaseAuthEvent {
  const FirebaseAuthPhoneCredentialReceived(this.credential);

  final PhoneAuthCredential credential;
}

/// Fired when Firebase phone verification fails. Not a UI action.
final class FirebaseAuthPhoneVerificationFailed extends FirebaseAuthEvent {
  const FirebaseAuthPhoneVerificationFailed(this.error);

  final FirebaseAuthException error;
}
