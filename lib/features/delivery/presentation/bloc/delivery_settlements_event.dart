import 'dart:async';

sealed class DeliverySettlementsEvent {
  const DeliverySettlementsEvent();
}

final class DeliverySettlementsStarted extends DeliverySettlementsEvent {
  DeliverySettlementsStarted({this.completer});

  final Completer<void>? completer;
}
