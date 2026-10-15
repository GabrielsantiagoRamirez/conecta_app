import 'dart:async';

sealed class DeliveryHomeEvent {
  const DeliveryHomeEvent();
}

final class DeliveryHomeStarted extends DeliveryHomeEvent {
  DeliveryHomeStarted({this.completer});

  final Completer<void>? completer;
}

final class DeliveryHomeSetOnline extends DeliveryHomeEvent {
  const DeliveryHomeSetOnline(this.online);

  final bool online;
}

final class DeliveryHomeUpdateLocation extends DeliveryHomeEvent {
  const DeliveryHomeUpdateLocation();
}
