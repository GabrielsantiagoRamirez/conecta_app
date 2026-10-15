import 'dart:async';

sealed class BusinessPointEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class BusinessPointStarted extends BusinessPointEvent {
  BusinessPointStarted(this.businessId);

  final int? businessId;
}

final class BusinessPointTerminalsRequested extends BusinessPointEvent {}

final class BusinessPointBusinessSelected extends BusinessPointEvent {
  BusinessPointBusinessSelected(this.businessId);

  final int businessId;
}

final class BusinessPointTerminalSelected extends BusinessPointEvent {
  BusinessPointTerminalSelected(this.terminalId);

  final String? terminalId;
}

final class BusinessPointPrintChanged extends BusinessPointEvent {
  BusinessPointPrintChanged(this.printTicket);

  final bool printTicket;
}

final class BusinessPointChargeRequested extends BusinessPointEvent {
  BusinessPointChargeRequested({
    required this.amountText,
    required this.description,
  });

  final String amountText;
  final String description;
}

final class BusinessPointPollRequested extends BusinessPointEvent {}

final class BusinessPointCancelRequested extends BusinessPointEvent {}

final class BusinessPointResetRequested extends BusinessPointEvent {}
