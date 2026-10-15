class DeliveryApplyPrefill {
  const DeliveryApplyPrefill({
    required this.countryCode,
    this.documentType,
    this.documentNumber = '',
    this.phone = '',
    this.birthDate,
  });

  final String countryCode;
  final String? documentType;
  final String documentNumber;
  final String phone;
  final DateTime? birthDate;
}

class DeliveryApplyState {
  const DeliveryApplyState({
    this.loadingProfile = true,
    this.saving = false,
    this.prefill,
    this.prefillNonce = 0,
    this.message,
    this.messageNonce = 0,
    this.submitted = false,
  });

  final bool loadingProfile;
  final bool saving;
  final DeliveryApplyPrefill? prefill;
  final int prefillNonce;
  final String? message;
  final int messageNonce;
  final bool submitted;

  DeliveryApplyState copyWith({
    bool? loadingProfile,
    bool? saving,
    DeliveryApplyPrefill? prefill,
    int? prefillNonce,
    String? message,
    int? messageNonce,
    bool? submitted,
  }) => DeliveryApplyState(
    loadingProfile: loadingProfile ?? this.loadingProfile,
    saving: saving ?? this.saving,
    prefill: prefill ?? this.prefill,
    prefillNonce: prefillNonce ?? this.prefillNonce,
    message: message ?? this.message,
    messageNonce: messageNonce ?? this.messageNonce,
    submitted: submitted ?? this.submitted,
  );
}
