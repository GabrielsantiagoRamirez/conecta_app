import 'dart:async';

import '../../../wallet/domain/entities/wallet_card.dart';

sealed class SecureShipmentEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class SecureShipmentListsRequested extends SecureShipmentEvent {}

final class SecureShipmentReceiverPicked extends SecureShipmentEvent {
  SecureShipmentReceiverPicked({required this.userId, required this.name});

  final String userId;
  final String name;
}

final class SecureShipmentCreateRequested extends SecureShipmentEvent {
  SecureShipmentCreateRequested({
    required this.originAddress,
    required this.destinationAddress,
    required this.totalAmount,
    required this.receiverUserId,
    required this.receiverName,
    this.productValue,
    this.shippingValue,
    this.insuranceValue,
    this.taxValue,
    this.commissionValue,
    this.logisticsCompany,
    this.trackingNumber,
    this.observations,
  });

  final String originAddress;
  final String destinationAddress;
  final double? totalAmount;
  final String? receiverUserId;
  final String? receiverName;
  final double? productValue;
  final double? shippingValue;
  final double? insuranceValue;
  final double? taxValue;
  final double? commissionValue;
  final String? logisticsCompany;
  final String? trackingNumber;
  final String? observations;
}

final class SecureShipmentOpened extends SecureShipmentEvent {
  SecureShipmentOpened(this.publicId);

  final String publicId;
}

final class SecureShipmentAcceptRequested extends SecureShipmentEvent {
  SecureShipmentAcceptRequested(this.publicId);

  final String publicId;
}

final class SecureShipmentRejectRequested extends SecureShipmentEvent {
  SecureShipmentRejectRequested(this.publicId);

  final String publicId;
}

final class SecureShipmentCancelRequested extends SecureShipmentEvent {
  SecureShipmentCancelRequested(this.publicId);

  final String publicId;
}

final class SecureShipmentCardsRequested extends SecureShipmentEvent {}

final class SecureShipmentHoldRequested extends SecureShipmentEvent {
  SecureShipmentHoldRequested({
    required this.publicId,
    required this.card,
  });

  final String publicId;
  final WalletCard card;
}

final class SecureShipmentGeneratePinsRequested extends SecureShipmentEvent {
  SecureShipmentGeneratePinsRequested(this.publicId);

  final String publicId;
}

final class SecureShipmentValidatePinRequested extends SecureShipmentEvent {
  SecureShipmentValidatePinRequested({
    required this.publicId,
    required this.pin,
    required this.role,
  });

  final String publicId;
  final String pin;
  final String role;
}

final class SecureShipmentSynchronizeRequested extends SecureShipmentEvent {
  SecureShipmentSynchronizeRequested(this.publicId);

  final String publicId;
}

final class SecureShipmentExecutePaymentRequested extends SecureShipmentEvent {
  SecureShipmentExecutePaymentRequested(this.publicId);

  final String publicId;
}

final class SecureShipmentReceiptRequested extends SecureShipmentEvent {
  SecureShipmentReceiptRequested(this.publicId);

  final String publicId;
}

final class SecureShipmentDisputeRequested extends SecureShipmentEvent {
  SecureShipmentDisputeRequested({required this.publicId, required this.reason});

  final String publicId;
  final String reason;
}

final class SecureShipmentNotice extends SecureShipmentEvent {
  SecureShipmentNotice(this.message);

  final String message;
}
