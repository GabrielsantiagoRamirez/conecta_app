class DeliveryAddressMapState {
  const DeliveryAddressMapState({
    this.address = '',
    this.loadingAddress = true,
    this.searching = false,
    this.latitude,
    this.longitude,
    this.notifyParent = false,
    this.addressNonce = 0,
    this.cameraNonce = 0,
    this.cameraLatitude,
    this.cameraLongitude,
    this.notice,
    this.noticeNonce = 0,
  });

  final String address;
  final bool loadingAddress;
  final bool searching;
  final double? latitude;
  final double? longitude;
  final bool notifyParent;
  final int addressNonce;
  final int cameraNonce;
  final double? cameraLatitude;
  final double? cameraLongitude;
  final String? notice;
  final int noticeNonce;

  DeliveryAddressMapState copyWith({
    String? address,
    bool? loadingAddress,
    bool? searching,
    double? latitude,
    double? longitude,
    bool? notifyParent,
    int? addressNonce,
    int? cameraNonce,
    double? cameraLatitude,
    double? cameraLongitude,
    String? notice,
    int? noticeNonce,
  }) => DeliveryAddressMapState(
    address: address ?? this.address,
    loadingAddress: loadingAddress ?? this.loadingAddress,
    searching: searching ?? this.searching,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    notifyParent: notifyParent ?? this.notifyParent,
    addressNonce: addressNonce ?? this.addressNonce,
    cameraNonce: cameraNonce ?? this.cameraNonce,
    cameraLatitude: cameraLatitude ?? this.cameraLatitude,
    cameraLongitude: cameraLongitude ?? this.cameraLongitude,
    notice: notice ?? this.notice,
    noticeNonce: noticeNonce ?? this.noticeNonce,
  );
}
