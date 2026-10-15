import 'dart:async';

sealed class CourierDeliveryEvent {
  const CourierDeliveryEvent();
}

final class CourierAvailableOrdersStarted extends CourierDeliveryEvent {
  CourierAvailableOrdersStarted({this.completer});

  final Completer<void>? completer;
}

final class CourierOrdersStarted extends CourierDeliveryEvent {
  CourierOrdersStarted({this.completer});

  final Completer<void>? completer;
}

final class CourierOrderDetailStarted extends CourierDeliveryEvent {
  const CourierOrderDetailStarted(this.orderId);

  final String orderId;
}

final class CourierOrderClaimRequested extends CourierDeliveryEvent {
  const CourierOrderClaimRequested(this.orderId);

  final String orderId;
}

final class CourierOrderActionRequested extends CourierDeliveryEvent {
  const CourierOrderActionRequested({
    required this.orderId,
    required this.action,
    this.pin,
  });

  final String orderId;
  final String action;
  final String? pin;
}
