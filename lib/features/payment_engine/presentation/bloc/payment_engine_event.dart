import 'dart:async';

import '../../domain/payment_engine_models.dart';
import '../../../wallet/presentation/widgets/transfer_directory_actions.dart';

sealed class PaymentEngineEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class PaymentEngineInboxRequested extends PaymentEngineEvent {}

final class PaymentEngineResolveRequested extends PaymentEngineEvent {
  PaymentEngineResolveRequested({this.token, this.payload, this.pin});

  final String? token;
  final String? payload;
  final String? pin;
}

final class PaymentEngineCreateRequested extends PaymentEngineEvent {
  PaymentEngineCreateRequested(this.command);

  final CreatePaymentEngineCommand command;
}

final class PaymentEngineModeChanged extends PaymentEngineEvent {
  PaymentEngineModeChanged(this.mode);

  final int mode;
}

final class PaymentEngineGeneratePinChanged extends PaymentEngineEvent {
  PaymentEngineGeneratePinChanged(this.generatePin);

  final bool generatePin;
}

final class PaymentEngineDirectoryChanged extends PaymentEngineEvent {
  PaymentEngineDirectoryChanged(this.action);

  final TransferDirectoryAction action;
}

final class PaymentEnginePayerLabeled extends PaymentEngineEvent {
  PaymentEnginePayerLabeled(this.label);

  final String? label;
}

final class PaymentEngineUpdateAmountRequested extends PaymentEngineEvent {
  PaymentEngineUpdateAmountRequested({required this.id, required this.amount});

  final int id;
  final double amount;
}

final class PaymentEnginePayRequested extends PaymentEngineEvent {
  PaymentEnginePayRequested(this.id);

  final int id;
}

final class PaymentEngineAuthorizeRequested extends PaymentEngineEvent {
  PaymentEngineAuthorizeRequested(this.id);

  final int id;
}

final class PaymentEngineRejectRequested extends PaymentEngineEvent {
  PaymentEngineRejectRequested(this.id, {this.reason});

  final int id;
  final String? reason;
}

final class PaymentEngineCancelRequested extends PaymentEngineEvent {
  PaymentEngineCancelRequested(this.id);

  final int id;
}
