import '../../domain/entities/delivery_models.dart';

enum CourierDeliveryStatus { initial, loading, loaded, failure }

class CourierDeliveryNotice {
  const CourierDeliveryNotice({
    required this.nonce,
    this.message,
    this.claimedOrderId,
  });

  final int nonce;
  final String? message;
  final String? claimedOrderId;
}

class CourierDeliveryState {
  const CourierDeliveryState({
    this.status = CourierDeliveryStatus.initial,
    this.availableOrders = const [],
    this.orders = const [],
    this.order,
    this.profile,
    this.errorMessage,
    this.claimingId,
    this.acting = false,
    this.courierLat,
    this.courierLng,
    this.notice,
  });

  final CourierDeliveryStatus status;
  final List<AvailableDeliveryOrder> availableOrders;
  final List<DeliveryOrder> orders;
  final DeliveryOrder? order;
  final DeliveryProfile? profile;
  final String? errorMessage;
  final String? claimingId;
  final bool acting;
  final double? courierLat;
  final double? courierLng;
  final CourierDeliveryNotice? notice;

  bool get showSpinner =>
      status == CourierDeliveryStatus.initial ||
      status == CourierDeliveryStatus.loading;

  CourierDeliveryState copyWith({
    CourierDeliveryStatus? status,
    List<AvailableDeliveryOrder>? availableOrders,
    List<DeliveryOrder>? orders,
    DeliveryOrder? order,
    DeliveryProfile? profile,
    bool clearProfile = false,
    String? errorMessage,
    bool clearError = false,
    String? claimingId,
    bool clearClaiming = false,
    bool? acting,
    double? courierLat,
    double? courierLng,
    CourierDeliveryNotice? notice,
  }) => CourierDeliveryState(
    status: status ?? this.status,
    availableOrders: availableOrders ?? this.availableOrders,
    orders: orders ?? this.orders,
    order: order ?? this.order,
    profile: clearProfile ? null : profile ?? this.profile,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    claimingId: clearClaiming ? null : claimingId ?? this.claimingId,
    acting: acting ?? this.acting,
    courierLat: courierLat ?? this.courierLat,
    courierLng: courierLng ?? this.courierLng,
    notice: notice ?? this.notice,
  );
}
