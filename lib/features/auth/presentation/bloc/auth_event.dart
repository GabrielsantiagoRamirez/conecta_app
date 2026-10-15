import 'dart:async';

sealed class AuthEvent {
  const AuthEvent();
}

final class AuthLogout extends AuthEvent {
  AuthLogout() : result = Completer<void>();

  final Completer<void> result;
}

final class AuthLoginRequested extends AuthEvent {
  const AuthLoginRequested({
    required this.email,
    required this.password,
    this.emitFailure = true,
  });

  final String email;
  final String password;
  final bool emitFailure;
}

final class AuthRegisterRequested extends AuthEvent {
  const AuthRegisterRequested({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.password,
    required this.identityDocument,
    required this.documentType,
    required this.countryCode,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String password;
  final String identityDocument;
  final String documentType;
  final String countryCode;
}

final class AuthLookupAccount extends AuthEvent {
  const AuthLookupAccount({required this.email, required this.countryCode});

  final String email;
  final String countryCode;
}

final class AuthSendEmailVerification extends AuthEvent {
  const AuthSendEmailVerification(this.email);

  final String email;
}

final class AuthVerifyEmailCode extends AuthEvent {
  const AuthVerifyEmailCode({required this.email, required this.code});

  final String email;
  final String code;
}
