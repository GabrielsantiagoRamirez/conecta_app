import 'dart:async';

sealed class ProfileEvent {
  final Completer<void> completer = Completer<void>();
}

final class ProfileLoad extends ProfileEvent {}

final class ProfileRefreshCiervoId extends ProfileEvent {}

final class ProfileUpdate extends ProfileEvent {
  ProfileUpdate({
    required this.firstName,
    required this.lastName,
    required this.email,
    this.phone,
    this.username,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String? phone;
  final String? username;
}

final class ProfileUploadPhoto extends ProfileEvent {
  ProfileUploadPhoto({required this.path, required this.fileName});

  final String path;
  final String fileName;
}

final class ProfileVerifyEmailWithCode extends ProfileEvent {
  ProfileVerifyEmailWithCode(this.code, {this.email});

  final String code;
  final String? email;
}

final class ProfileSendEmailCode extends ProfileEvent {
  ProfileSendEmailCode(this.email);

  final String email;
}

final class ProfileConfirmPhone extends ProfileEvent {}

final class ProfileLinkPhoneSave extends ProfileEvent {
  ProfileLinkPhoneSave({
    required this.phone,
    required this.countryCode,
    this.firebaseIdToken,
  });

  final String phone;
  final String countryCode;
  final String? firebaseIdToken;
}

final class ProfileSendLinkPhoneSms extends ProfileEvent {
  ProfileSendLinkPhoneSms({required this.phone, required this.countryCode});

  final String phone;
  final String countryCode;
}

final class ProfileLinkPhoneCodeSent extends ProfileEvent {
  ProfileLinkPhoneCodeSent(this.verificationId);

  final String verificationId;
}

final class ProfileLinkPhoneFailed extends ProfileEvent {
  ProfileLinkPhoneFailed(this.message);

  final String message;
}

final class ProfileConfirmLinkPhoneSms extends ProfileEvent {
  ProfileConfirmLinkPhoneSms({
    required this.phone,
    required this.countryCode,
    required this.verificationId,
    required this.smsCode,
  });

  final String phone;
  final String countryCode;
  final String verificationId;
  final String smsCode;
}

final class ProfileOpenEmailVerification extends ProfileEvent {}

final class ProfileSyncFirebaseVerification extends ProfileEvent {}
