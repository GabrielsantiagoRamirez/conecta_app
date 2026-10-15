import '../../../wallet/domain/entities/nfc_models.dart';
import '../../domain/entities/delivery_models.dart';

enum CustomerOrdersStatus { initial, loading, loaded, failure }

class CustomerOrderNotice {
  const CustomerOrderNotice({
    required this.nonce,
    this.message,
    this.showWalletReceipt = false,
    this.nfcSession,
    this.nfcError,
  });

  final int nonce;
  final String? message;
  final bool showWalletReceipt;
  final NfcSession? nfcSession;
  final Object? nfcError;
}

class CustomerOrdersState {
  const CustomerOrdersState({
    this.status = CustomerOrdersStatus.initial,
    this.orders = const [],
    this.errorMessage,
    this.orderId,
    this.order,
    this.busy = false,
    this.trackedCourierLat,
    this.trackedCourierLng,
    this.notice,
  });

  final CustomerOrdersStatus status;
  final List<DeliveryOrder> orders;
  final String? errorMessage;
  final String? orderId;
  final DeliveryOrder? order;
  final bool busy;
  final double? trackedCourierLat;
  final double? trackedCourierLng;
  final CustomerOrderNotice? notice;

  bool get showListSpinner =>
      orders.isEmpty &&
      (status == CustomerOrdersStatus.initial ||
          status == CustomerOrdersStatus.loading);

  CustomerOrdersState copyWith({
    CustomerOrdersStatus? status,
    List<DeliveryOrder>? orders,
    String? errorMessage,
    bool clearError = false,
    String? orderId,
    DeliveryOrder? order,
    bool? busy,
    double? trackedCourierLat,
    double? trackedCourierLng,
    CustomerOrderNotice? notice,
  }) => CustomerOrdersState(
    status: status ?? this.status,
    orders: orders ?? this.orders,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    orderId: orderId ?? this.orderId,
    order: order ?? this.order,
    busy: busy ?? this.busy,
    trackedCourierLat: trackedCourierLat ?? this.trackedCourierLat,
    trackedCourierLng: trackedCourierLng ?? this.trackedCourierLng,
    notice: notice ?? this.notice,
  );
}
