import 'dart:async';

import '../../../wallet/presentation/widgets/transfer_directory_actions.dart';

sealed class PinP2PEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class PinP2PDirectorySelected extends PinP2PEvent {
  PinP2PDirectorySelected(this.action);

  final TransferDirectoryAction? action;
}

final class PinP2PPayerLabeled extends PinP2PEvent {
  PinP2PPayerLabeled(this.label);

  final String? label;
}

final class PinP2PNotice extends PinP2PEvent {
  PinP2PNotice(this.message);

  final String? message;
}

final class PinP2PVerifyRequested extends PinP2PEvent {
  PinP2PVerifyRequested({
    required this.paymentPinId,
    required this.pin,
    required this.amount,
  });

  final String paymentPinId;
  final String pin;
  final double? amount;
}

final class PinP2PPayRequested extends PinP2PEvent {
  PinP2PPayRequested({
    required this.paymentPinId,
    required this.pin,
    required this.amount,
    required this.description,
    required this.currency,
  });

  final String paymentPinId;
  final String pin;
  final double amount;
  final String description;
  final String currency;
}
