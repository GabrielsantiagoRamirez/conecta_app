import 'dart:async';

sealed class CustomerOrdersEvent {
  const CustomerOrdersEvent();
}

final class CustomerOrdersStarted extends CustomerOrdersEvent {
  CustomerOrdersStarted({this.showLoading = true, this.completer});

  final bool showLoading;
  final Completer<void>? completer;
}

final class CustomerOrderDetailStarted extends CustomerOrdersEvent {
  CustomerOrderDetailStarted(this.orderId, {this.completer});

  final String orderId;
  final Completer<void>? completer;
}

final class CustomerOrderTrackingTicked extends CustomerOrdersEvent {
  const CustomerOrderTrackingTicked(
    this.orderId, {
    this.includeOrderRefresh = false,
  });

  final String orderId;
  final bool includeOrderRefresh;
}

final class CustomerOrderPayRequested extends CustomerOrdersEvent {
  const CustomerOrderPayRequested({
    required this.orderId,
    required this.method,
  });

  final String orderId;
  final String method;
}

final class CustomerOrderNfcRequested extends CustomerOrdersEvent {
  const CustomerOrderNfcRequested(this.orderId);

  final String orderId;
}

final class CustomerOrderTipRequested extends CustomerOrdersEvent {
  const CustomerOrderTipRequested({
    required this.orderId,
    required this.amount,
  });

  final String orderId;
  final double amount;
}

final class CustomerOrderReturnRequested extends CustomerOrdersEvent {
  const CustomerOrderReturnRequested({
    required this.orderId,
    required this.reason,
  });

  final String orderId;
  final String reason;
}

final class CustomerOrderRateRequested extends CustomerOrdersEvent {
  const CustomerOrderRateRequested({
    required this.orderId,
    required this.rating,
    this.comment,
  });

  final String orderId;
  final int rating;
  final String? comment;
}
