import 'dart:async';

import '../../domain/entities/ciervo_pin.dart';

sealed class PinsEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class PinsLoadRequested extends PinsEvent {
  PinsLoadRequested({
    required this.walletCardId,
    required this.currency,
  });

  final String walletCardId;
  final String currency;
}

final class PinsRefreshDurableRequested extends PinsEvent {
  PinsRefreshDurableRequested({
    required this.walletCardId,
    required this.currency,
    this.forceRefresh = false,
  });

  final String walletCardId;
  final String currency;
  final bool forceRefresh;
}

final class PinsCreatePaymentRequested extends PinsEvent {
  PinsCreatePaymentRequested({
    required this.walletCardId,
    required this.businessId,
    required this.amount,
    required this.currency,
  });

  final String walletCardId;
  final String businessId;
  final double amount;
  final String currency;
}

final class PinsCancelRequested extends PinsEvent {
  PinsCancelRequested(this.pin);

  final CiervoPin pin;
}

final class PinsHelpStatusRequested extends PinsEvent {}

final class PinsHelpSeen extends PinsEvent {}
