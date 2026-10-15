sealed class DeliveryAddressMapEvent {
  const DeliveryAddressMapEvent();
}

final class DeliveryAddressReverseRequested extends DeliveryAddressMapEvent {
  const DeliveryAddressReverseRequested({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
}

final class DeliveryAddressSearchRequested extends DeliveryAddressMapEvent {
  const DeliveryAddressSearchRequested(this.query);

  final String query;
}

final class DeliveryAddressMyLocationRequested extends DeliveryAddressMapEvent {
  const DeliveryAddressMyLocationRequested();
}
