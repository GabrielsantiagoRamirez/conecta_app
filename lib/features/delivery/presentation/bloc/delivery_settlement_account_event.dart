import 'dart:async';

import '../../domain/entities/delivery_models.dart';

sealed class DeliverySettlementAccountEvent {
  const DeliverySettlementAccountEvent();
}

final class DeliverySettlementAccountStarted
    extends DeliverySettlementAccountEvent {
  DeliverySettlementAccountStarted({this.completer});

  final Completer<void>? completer;
}

final class DeliverySettlementCountryChanged
    extends DeliverySettlementAccountEvent {
  const DeliverySettlementCountryChanged(this.countryCode);

  final String countryCode;
}

final class DeliverySettlementMethodChanged
    extends DeliverySettlementAccountEvent {
  const DeliverySettlementMethodChanged(this.methodCode);

  final String? methodCode;
}

final class DeliverySettlementBankChanged
    extends DeliverySettlementAccountEvent {
  const DeliverySettlementBankChanged(this.bankId);

  final String? bankId;
}

final class DeliverySettlementAccountTypeChanged
    extends DeliverySettlementAccountEvent {
  const DeliverySettlementAccountTypeChanged(this.accountType);

  final String? accountType;
}

final class DeliverySettlementSaveRequested
    extends DeliverySettlementAccountEvent {
  const DeliverySettlementSaveRequested(this.account);

  final DeliverySettlementAccount account;
}
