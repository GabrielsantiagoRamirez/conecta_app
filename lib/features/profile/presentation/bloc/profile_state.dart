import '../../domain/entities/user_profile.dart';

enum ProfileStatus {
  initial,
  loading,
  loaded,
  saving,
  uploadingPhoto,
  saved,
  empty,
  failure,
}

class ProfileState {
  const ProfileState({
    this.status = ProfileStatus.initial,
    this.profile,
    this.ciervoUserCode,
    this.errorMessage,
    this.emailCodeBusy = false,
    this.emailCodeSent = false,
    this.emailActionMessage,
    this.emailActionSuccess = false,
    this.phoneConfirmBusy = false,
    this.phoneConfirmMessage,
    this.phoneConfirmSuccess = false,
    this.linkPhoneBusy = false,
    this.linkPhoneError,
    this.linkPhoneVerificationId,
    this.linkPhoneSaved = false,
  });

  final ProfileStatus status;
  final UserProfile? profile;
  final String? ciervoUserCode;
  final String? errorMessage;
  final bool emailCodeBusy;
  final bool emailCodeSent;
  final String? emailActionMessage;
  final bool emailActionSuccess;
  final bool phoneConfirmBusy;
  final String? phoneConfirmMessage;
  final bool phoneConfirmSuccess;
  final bool linkPhoneBusy;
  final String? linkPhoneError;
  final String? linkPhoneVerificationId;
  final bool linkPhoneSaved;

  bool get isLoading => status == ProfileStatus.loading;

  bool get isSaving => status == ProfileStatus.saving;
  bool get isUploadingPhoto => status == ProfileStatus.uploadingPhoto;

  ProfileState copyWith({
    ProfileStatus? status,
    UserProfile? profile,
    String? ciervoUserCode,
    String? errorMessage,
    bool clearError = false,
    bool clearCiervoUserCode = false,
    bool? emailCodeBusy,
    bool? emailCodeSent,
    String? emailActionMessage,
    bool clearEmailAction = false,
    bool? emailActionSuccess,
    bool? phoneConfirmBusy,
    String? phoneConfirmMessage,
    bool clearPhoneConfirm = false,
    bool? phoneConfirmSuccess,
    bool? linkPhoneBusy,
    String? linkPhoneError,
    bool clearLinkPhoneError = false,
    String? linkPhoneVerificationId,
    bool clearLinkPhoneVerificationId = false,
    bool? linkPhoneSaved,
  }) {
    return ProfileState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      ciervoUserCode: clearCiervoUserCode
          ? null
          : ciervoUserCode ?? this.ciervoUserCode,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      emailCodeBusy: emailCodeBusy ?? this.emailCodeBusy,
      emailCodeSent: emailCodeSent ?? this.emailCodeSent,
      emailActionMessage: clearEmailAction
          ? null
          : emailActionMessage ?? this.emailActionMessage,
      emailActionSuccess: emailActionSuccess ?? this.emailActionSuccess,
      phoneConfirmBusy: phoneConfirmBusy ?? this.phoneConfirmBusy,
      phoneConfirmMessage: clearPhoneConfirm
          ? null
          : phoneConfirmMessage ?? this.phoneConfirmMessage,
      phoneConfirmSuccess: phoneConfirmSuccess ?? this.phoneConfirmSuccess,
      linkPhoneBusy: linkPhoneBusy ?? this.linkPhoneBusy,
      linkPhoneError: clearLinkPhoneError
          ? null
          : linkPhoneError ?? this.linkPhoneError,
      linkPhoneVerificationId: clearLinkPhoneVerificationId
          ? null
          : linkPhoneVerificationId ?? this.linkPhoneVerificationId,
      linkPhoneSaved: linkPhoneSaved ?? this.linkPhoneSaved,
    );
  }
}
