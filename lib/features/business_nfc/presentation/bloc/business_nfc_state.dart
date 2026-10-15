import '../../domain/business_nfc_models.dart';

enum BusinessNfcEffect { none, charged, failed }

class BusinessNfcState {
  const BusinessNfcState({
    this.busy = false,
    this.credential,
    this.validation,
    this.charge,
    this.message,
    this.effect = BusinessNfcEffect.none,
    this.effectSerial = 0,
  });

  final bool busy;
  final BusinessNfcCredential? credential;
  final BusinessNfcValidation? validation;
  final BusinessNfcCharge? charge;
  final String? message;
  final BusinessNfcEffect effect;
  final int effectSerial;

  BusinessNfcState copyWith({
    bool? busy,
    BusinessNfcCredential? credential,
    bool clearCredential = false,
    BusinessNfcValidation? validation,
    bool clearValidation = false,
    BusinessNfcCharge? charge,
    String? message,
    bool clearMessage = false,
    BusinessNfcEffect? effect,
    int? effectSerial,
  }) {
    return BusinessNfcState(
      busy: busy ?? this.busy,
      credential: clearCredential ? null : credential ?? this.credential,
      validation: clearValidation ? null : validation ?? this.validation,
      charge: charge ?? this.charge,
      message: clearMessage ? null : message ?? this.message,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}
