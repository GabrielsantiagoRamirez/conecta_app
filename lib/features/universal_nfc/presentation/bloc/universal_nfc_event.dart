import 'dart:async';

import '../../domain/entities/universal_nfc_payment.dart';

sealed class UniversalNfcPayEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class UniversalNfcPayStarted extends UniversalNfcPayEvent {}

final class UniversalNfcPayContinueRequested extends UniversalNfcPayEvent {
  UniversalNfcPayContinueRequested(this.amount);

  final double? amount;
}

final class UniversalNfcPayMethodsRequested extends UniversalNfcPayEvent {}

final class UniversalNfcPayMethodSelected extends UniversalNfcPayEvent {
  UniversalNfcPayMethodSelected(this.method);

  final SavedPaymentMethod method;
}

final class UniversalNfcPayQuoteRequested extends UniversalNfcPayEvent {
  UniversalNfcPayQuoteRequested(this.amount);

  final double? amount;
}

final class UniversalNfcPayCreateRequested extends UniversalNfcPayEvent {
  UniversalNfcPayCreateRequested({required this.amount, required this.merchantName});

  final double? amount;
  final String merchantName;
}

final class UniversalNfcPayBackRequested extends UniversalNfcPayEvent {}

sealed class KidUniversalNfcPayEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class KidUniversalNfcPayStarted extends KidUniversalNfcPayEvent {}

final class KidUniversalNfcPayQuoteRequested extends KidUniversalNfcPayEvent {
  KidUniversalNfcPayQuoteRequested(this.amount);

  final double? amount;
}

final class KidUniversalNfcPayCreateRequested extends KidUniversalNfcPayEvent {
  KidUniversalNfcPayCreateRequested(this.amount);

  final double? amount;
}

final class KidUniversalNfcPayBackRequested extends KidUniversalNfcPayEvent {}

sealed class UniversalNfcSessionEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class UniversalNfcSessionStarted extends UniversalNfcSessionEvent {}

final class UniversalNfcSessionPollRequested extends UniversalNfcSessionEvent {}

final class UniversalNfcSessionConfirmRequested extends UniversalNfcSessionEvent {}

final class UniversalNfcSessionCancelRequested extends UniversalNfcSessionEvent {}

sealed class UniversalNfcMethodsEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class UniversalNfcMethodsLoadRequested extends UniversalNfcMethodsEvent {}

final class UniversalNfcMethodsSetDefaultRequested extends UniversalNfcMethodsEvent {
  UniversalNfcMethodsSetDefaultRequested(this.method);

  final SavedPaymentMethod method;
}

final class UniversalNfcMethodsDeleteRequested extends UniversalNfcMethodsEvent {
  UniversalNfcMethodsDeleteRequested(this.method);

  final SavedPaymentMethod method;
}

sealed class AddPaymentMethodEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class AddPaymentMethodStarted extends AddPaymentMethodEvent {}

final class AddPaymentMethodCountryChanged extends AddPaymentMethodEvent {
  AddPaymentMethodCountryChanged(this.countryCode);

  final String countryCode;
}

final class AddPaymentMethodIdentificationChanged extends AddPaymentMethodEvent {
  AddPaymentMethodIdentificationChanged(this.identificationType);

  final String identificationType;
}

final class AddPaymentMethodDefaultChanged extends AddPaymentMethodEvent {
  AddPaymentMethodDefaultChanged(this.setAsDefault);

  final bool setAsDefault;
}

final class AddPaymentMethodSubmitRequested extends AddPaymentMethodEvent {
  AddPaymentMethodSubmitRequested({
    required this.number,
    required this.cvv,
    required this.holderName,
    required this.month,
    required this.year,
    required this.document,
  });

  final String number;
  final String cvv;
  final String holderName;
  final String month;
  final String year;
  final String document;
}

final class AddPaymentMethodRetryRequested extends AddPaymentMethodEvent {}

sealed class KidsNfcApprovalsEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class KidsNfcApprovalsLoadRequested extends KidsNfcApprovalsEvent {}

final class KidsNfcApprovalRequested extends KidsNfcApprovalsEvent {
  KidsNfcApprovalRequested(this.item);

  final KidsNfcParentApproval item;
}

final class KidsNfcRejectionRequested extends KidsNfcApprovalsEvent {
  KidsNfcRejectionRequested(this.item);

  final KidsNfcParentApproval item;
}
