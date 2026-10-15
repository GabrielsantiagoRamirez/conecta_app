import 'dart:async';

sealed class FamilyPaymentMethodsEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class FamilyPaymentMethodsLoad extends FamilyPaymentMethodsEvent {}

final class FamilyPaymentMethodsDeleteCard extends FamilyPaymentMethodsEvent {
  FamilyPaymentMethodsDeleteCard(this.cardId);

  final String cardId;
}

final class FamilyPaymentMethodsSetPrimary extends FamilyPaymentMethodsEvent {
  FamilyPaymentMethodsSetPrimary(this.cardId);

  final String cardId;
}

final class FamilyPaymentMethodsSetBackup extends FamilyPaymentMethodsEvent {
  FamilyPaymentMethodsSetBackup(this.cardId);

  final String cardId;
}

final class FamilyPaymentMethodsFreeze extends FamilyPaymentMethodsEvent {
  FamilyPaymentMethodsFreeze(this.cardId, {this.reason});

  final String cardId;
  final String? reason;
}

final class FamilyPaymentMethodsUnfreeze extends FamilyPaymentMethodsEvent {
  FamilyPaymentMethodsUnfreeze(this.cardId);

  final String cardId;
}

final class FamilyPaymentMethodsUpdateAlias extends FamilyPaymentMethodsEvent {
  FamilyPaymentMethodsUpdateAlias({required this.cardId, required this.alias});

  final String cardId;
  final String alias;
}

final class FamilyPaymentMethodsAddCard extends FamilyPaymentMethodsEvent {
  FamilyPaymentMethodsAddCard({
    required this.cardToken,
    required this.brand,
    required this.last4,
    required this.expiryMonth,
    required this.expiryYear,
    required this.holderName,
    this.alias,
  });

  final String cardToken;
  final String brand;
  final String last4;
  final int expiryMonth;
  final int expiryYear;
  final String holderName;
  final String? alias;
}

final class FamilyPaymentMethodsVerifyCard extends FamilyPaymentMethodsEvent {
  FamilyPaymentMethodsVerifyCard(this.cardId);

  final String cardId;
}
