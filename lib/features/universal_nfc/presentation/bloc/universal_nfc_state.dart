import '../../domain/entities/payment_quote.dart';
import '../../domain/entities/universal_nfc_payment.dart';

enum UniversalNfcPayStep { amount, methods, summary }

enum UniversalNfcPayEffect { none, sessionReady }

class UniversalNfcPayState {
  const UniversalNfcPayState({
    this.step = UniversalNfcPayStep.amount,
    this.methods = const [],
    this.selectedMethod,
    this.quote,
    this.payment,
    this.loading = false,
    this.errorMessage,
    this.currency = '',
    this.effect = UniversalNfcPayEffect.none,
    this.effectSerial = 0,
  });

  final UniversalNfcPayStep step;
  final List<SavedPaymentMethod> methods;
  final SavedPaymentMethod? selectedMethod;
  final PaymentQuote? quote;
  final UniversalNfcPayment? payment;
  final bool loading;
  final String? errorMessage;
  final String currency;
  final UniversalNfcPayEffect effect;
  final int effectSerial;

  UniversalNfcPayState copyWith({
    UniversalNfcPayStep? step,
    List<SavedPaymentMethod>? methods,
    SavedPaymentMethod? selectedMethod,
    bool clearSelected = false,
    PaymentQuote? quote,
    bool clearQuote = false,
    UniversalNfcPayment? payment,
    bool? loading,
    String? errorMessage,
    bool clearError = false,
    String? currency,
    UniversalNfcPayEffect? effect,
    int? effectSerial,
  }) {
    return UniversalNfcPayState(
      step: step ?? this.step,
      methods: methods ?? this.methods,
      selectedMethod: clearSelected
          ? null
          : selectedMethod ?? this.selectedMethod,
      quote: clearQuote ? null : quote ?? this.quote,
      payment: payment ?? this.payment,
      loading: loading ?? this.loading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      currency: currency ?? this.currency,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}

enum KidUniversalNfcPayStep { amount, summary }

enum KidUniversalNfcPayEffect { none, sessionReady }

class KidUniversalNfcPayState {
  const KidUniversalNfcPayState({
    this.step = KidUniversalNfcPayStep.amount,
    this.quote,
    this.payment,
    this.childProfileId,
    this.currency = '',
    this.country = '',
    this.loading = true,
    this.errorMessage,
    this.effect = KidUniversalNfcPayEffect.none,
    this.effectSerial = 0,
  });

  final KidUniversalNfcPayStep step;
  final PaymentQuote? quote;
  final UniversalNfcPayment? payment;
  final int? childProfileId;
  final String currency;
  final String country;
  final bool loading;
  final String? errorMessage;
  final KidUniversalNfcPayEffect effect;
  final int effectSerial;

  KidUniversalNfcPayState copyWith({
    KidUniversalNfcPayStep? step,
    PaymentQuote? quote,
    bool clearQuote = false,
    UniversalNfcPayment? payment,
    int? childProfileId,
    String? currency,
    String? country,
    bool? loading,
    String? errorMessage,
    bool clearError = false,
    KidUniversalNfcPayEffect? effect,
    int? effectSerial,
  }) {
    return KidUniversalNfcPayState(
      step: step ?? this.step,
      quote: clearQuote ? null : quote ?? this.quote,
      payment: payment ?? this.payment,
      childProfileId: childProfileId ?? this.childProfileId,
      currency: currency ?? this.currency,
      country: country ?? this.country,
      loading: loading ?? this.loading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}

enum UniversalNfcSessionEffect { none, approved, failed, cancelled, confirmFailed }

class UniversalNfcSessionState {
  const UniversalNfcSessionState({
    required this.payment,
    required this.merchantLabel,
    this.confirming = false,
    this.cancelling = false,
    this.finished = false,
    this.message,
    this.effect = UniversalNfcSessionEffect.none,
    this.effectSerial = 0,
  });

  final UniversalNfcPayment payment;
  final String merchantLabel;
  final bool confirming;
  final bool cancelling;
  final bool finished;
  final String? message;
  final UniversalNfcSessionEffect effect;
  final int effectSerial;

  UniversalNfcSessionState copyWith({
    UniversalNfcPayment? payment,
    bool? confirming,
    bool? cancelling,
    bool? finished,
    String? message,
    bool clearMessage = false,
    UniversalNfcSessionEffect? effect,
    int? effectSerial,
  }) {
    return UniversalNfcSessionState(
      payment: payment ?? this.payment,
      merchantLabel: merchantLabel,
      confirming: confirming ?? this.confirming,
      cancelling: cancelling ?? this.cancelling,
      finished: finished ?? this.finished,
      message: clearMessage ? null : message ?? this.message,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}

enum UniversalNfcMethodsEffect { none, notice, failed }

class UniversalNfcMethodsState {
  const UniversalNfcMethodsState({
    this.methods = const [],
    this.loading = true,
    this.errorMessage,
    this.busyId,
    this.notice,
    this.effect = UniversalNfcMethodsEffect.none,
    this.effectSerial = 0,
  });

  final List<SavedPaymentMethod> methods;
  final bool loading;
  final String? errorMessage;
  final String? busyId;
  final String? notice;
  final UniversalNfcMethodsEffect effect;
  final int effectSerial;

  UniversalNfcMethodsState copyWith({
    List<SavedPaymentMethod>? methods,
    bool? loading,
    String? errorMessage,
    bool clearError = false,
    String? busyId,
    bool clearBusy = false,
    String? notice,
    UniversalNfcMethodsEffect? effect,
    int? effectSerial,
  }) {
    return UniversalNfcMethodsState(
      methods: methods ?? this.methods,
      loading: loading ?? this.loading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      busyId: clearBusy ? null : busyId ?? this.busyId,
      notice: notice ?? this.notice,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}

enum AddPaymentMethodStep { form, validating, success, error }

enum AddPaymentMethodEffect { none, saved, failed }

class AddPaymentMethodState {
  const AddPaymentMethodState({
    this.step = AddPaymentMethodStep.form,
    this.errorMessage,
    this.submitting = false,
    this.setAsDefault = true,
    this.countryCode = '',
    String? identificationType,
    this.resolvingCountry = true,
    this.assumedDefaultCountry = false,
    this.effect = AddPaymentMethodEffect.none,
    this.effectSerial = 0,
  }) : identificationType =
           identificationType ??
           _defaultIdentification;

  static const _defaultIdentification = 'RUT';

  final AddPaymentMethodStep step;
  final String? errorMessage;
  final bool submitting;
  final bool setAsDefault;
  final String countryCode;
  final String identificationType;
  final bool resolvingCountry;
  final bool assumedDefaultCountry;
  final AddPaymentMethodEffect effect;
  final int effectSerial;

  AddPaymentMethodState copyWith({
    AddPaymentMethodStep? step,
    String? errorMessage,
    bool clearError = false,
    bool? submitting,
    bool? setAsDefault,
    String? countryCode,
    String? identificationType,
    bool? resolvingCountry,
    bool? assumedDefaultCountry,
    AddPaymentMethodEffect? effect,
    int? effectSerial,
  }) {
    return AddPaymentMethodState(
      step: step ?? this.step,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      submitting: submitting ?? this.submitting,
      setAsDefault: setAsDefault ?? this.setAsDefault,
      countryCode: countryCode ?? this.countryCode,
      identificationType: identificationType ?? this.identificationType,
      resolvingCountry: resolvingCountry ?? this.resolvingCountry,
      assumedDefaultCountry: assumedDefaultCountry ?? this.assumedDefaultCountry,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}

enum KidsNfcApprovalsEffect { none, notice, failed }

class KidsNfcApprovalsState {
  const KidsNfcApprovalsState({
    this.items = const [],
    this.loading = true,
    this.errorMessage,
    this.actionId,
    this.notice,
    this.effect = KidsNfcApprovalsEffect.none,
    this.effectSerial = 0,
  });

  final List<KidsNfcParentApproval> items;
  final bool loading;
  final String? errorMessage;
  final String? actionId;
  final String? notice;
  final KidsNfcApprovalsEffect effect;
  final int effectSerial;

  KidsNfcApprovalsState copyWith({
    List<KidsNfcParentApproval>? items,
    bool? loading,
    String? errorMessage,
    bool clearError = false,
    String? actionId,
    bool clearAction = false,
    String? notice,
    KidsNfcApprovalsEffect? effect,
    int? effectSerial,
  }) {
    return KidsNfcApprovalsState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      actionId: clearAction ? null : actionId ?? this.actionId,
      notice: notice ?? this.notice,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}
