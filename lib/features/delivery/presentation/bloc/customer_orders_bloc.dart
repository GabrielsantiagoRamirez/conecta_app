import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/kids/selected_kid_context.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../../payments/domain/entities/payment_intent.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import 'customer_orders_event.dart';
import 'customer_orders_state.dart';

export 'customer_orders_event.dart';
export 'customer_orders_state.dart';

class CustomerOrdersBloc
    extends Bloc<CustomerOrdersEvent, CustomerOrdersState> {
  CustomerOrdersBloc(
    this._repository, {
    required KidsRepository kidsRepository,
    required WalletRepository walletRepository,
    required PaymentsRepository paymentsRepository,
    required SelectedKidContext selectedKidContext,
  }) : _kidsRepository = kidsRepository,
       _walletRepository = walletRepository,
       _paymentsRepository = paymentsRepository,
       _selectedKidContext = selectedKidContext,
       super(const CustomerOrdersState()) {
    on<CustomerOrdersStarted>(_onList, transformer: restartable());
    on<CustomerOrderDetailStarted>(_onDetail, transformer: restartable());
    on<CustomerOrderTrackingTicked>(_onTracking, transformer: restartable());
    on<CustomerOrderPayRequested>(_onPay, transformer: droppable());
    on<CustomerOrderNfcRequested>(_onNfc, transformer: droppable());
    on<CustomerOrderTipRequested>(_onTip, transformer: droppable());
    on<CustomerOrderReturnRequested>(_onReturn, transformer: droppable());
    on<CustomerOrderRateRequested>(_onRate, transformer: droppable());
  }

  final DeliveryRepository _repository;
  final KidsRepository _kidsRepository;
  final WalletRepository _walletRepository;
  final PaymentsRepository _paymentsRepository;
  final SelectedKidContext _selectedKidContext;
  Timer? _trackTimer;
  int _noticeNonce = 0;

  @override
  Future<void> close() {
    _trackTimer?.cancel();
    return super.close();
  }

  Future<void> _onList(
    CustomerOrdersStarted event,
    Emitter<CustomerOrdersState> emit,
  ) async {
    try {
      if (event.showLoading) {
        emit(
          state.copyWith(
            status: CustomerOrdersStatus.loading,
            clearError: true,
          ),
        );
      }
      final result = await _repository.customerOrders();
      if (isClosed || emit.isDone) return;
      result.when(
        success: (orders) => emit(
          state.copyWith(
            status: CustomerOrdersStatus.loaded,
            orders: orders,
            clearError: true,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: state.orders.isEmpty
                ? CustomerOrdersStatus.failure
                : CustomerOrdersStatus.loaded,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      _complete(event.completer);
    }
  }

  Future<void> _onDetail(
    CustomerOrderDetailStarted event,
    Emitter<CustomerOrdersState> emit,
  ) async {
    try {
      _trackTimer?.cancel();
      final result = await _repository.customerOrder(event.orderId);
      if (isClosed || emit.isDone) return;
      result.when(
        success: (order) {
          emit(
            state.copyWith(
              status: CustomerOrdersStatus.loaded,
              orderId: event.orderId,
              order: order,
              clearError: true,
            ),
          );
          _configureTracking(event.orderId, order);
        },
        failure: (error) => emit(
          state.copyWith(
            status: state.order == null
                ? CustomerOrdersStatus.failure
                : state.status,
            orderId: event.orderId,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      _complete(event.completer);
    }
  }

  void _configureTracking(String orderId, DeliveryOrder order) {
    _trackTimer?.cancel();
    if (!order.isTrackableOnMap) return;
    add(CustomerOrderTrackingTicked(orderId));
    _trackTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (isClosed) return;
      add(CustomerOrderTrackingTicked(orderId, includeOrderRefresh: true));
    });
  }

  Future<void> _onTracking(
    CustomerOrderTrackingTicked event,
    Emitter<CustomerOrdersState> emit,
  ) async {
    final result = await _repository.tracking(event.orderId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (points) {
        if (points.isEmpty) return;
        final latest = points.first;
        emit(
          state.copyWith(
            trackedCourierLat: latest.latitude,
            trackedCourierLng: latest.longitude,
          ),
        );
      },
      failure: (_) {},
    );
    if (!event.includeOrderRefresh) return;
    final orderResult = await _repository.customerOrder(event.orderId);
    if (isClosed || emit.isDone) return;
    orderResult.when(
      success: (order) => emit(state.copyWith(order: order)),
      failure: (_) {},
    );
  }

  Future<void> _onPay(
    CustomerOrderPayRequested event,
    Emitter<CustomerOrdersState> emit,
  ) async {
    emit(state.copyWith(busy: true));
    var method = event.method;
    String? walletCardId;
    String? childWalletCardId;
    final kidId = _selectedKidContext.kidId;

    if (method == 'KidsWallet') {
      if (kidId == null) {
        _notify(
          emit,
          message: 'Activa el modo menor para pagar con wallet Kids.',
        );
        return;
      }
      final cards = await _kidsRepository.childWalletCards(kidId);
      if (isClosed || emit.isDone) return;
      cards.when(
        success: (items) {
          for (final item in items) {
            if (item is Map) {
              final map = Map<String, dynamic>.from(item);
              final isPrimary = map['isPrimary'] == true;
              final id = '${map['id'] ?? map['cardId'] ?? ''}';
              if (id.isNotEmpty && (isPrimary || childWalletCardId == null)) {
                childWalletCardId = id;
                if (isPrimary) break;
              }
            }
          }
        },
        failure: (_) {},
      );
      if (childWalletCardId == null) {
        _notify(emit, message: 'El menor no tiene tarjeta wallet disponible.');
        return;
      }
      method = 'KidsWallet';
    }

    if (method == 'wallet') {
      final cards = await _walletRepository.cards();
      if (isClosed || emit.isDone) return;
      WalletCard? selected;
      cards.when(
        success: (items) {
          selected =
              items.where((card) => card.isPrimary).firstOrNull ??
              items.firstOrNull;
          walletCardId = selected?.id;
        },
        failure: (_) {},
      );
      final card = selected;
      if (walletCardId == null || card == null) {
        _notify(emit, message: 'No tienes tarjeta wallet disponible.');
        return;
      }
      final total = state.order?.totalAmount?.toDouble() ?? 0;
      if (total > 0 && !card.canSpend(total)) {
        _notify(
          emit,
          message:
              'Saldo disponible insuficiente (COP ${card.availableBalance.toStringAsFixed(0)}).',
        );
        return;
      }
    }

    if (method == 'mercadopago') {
      final key =
          'delivery-${event.orderId}-${DateTime.now().microsecondsSinceEpoch}';
      final intentResult = await _paymentsRepository.createDeliveryPayment(
        deliveryOrderId: event.orderId,
        idempotencyKey: key,
      );
      if (isClosed || emit.isDone) return;
      PaymentIntent? created;
      Object? createError;
      intentResult.when(
        success: (intent) => created = intent,
        failure: (error) => createError = error,
      );
      if (isClosed || emit.isDone) return;
      final intent = created;
      if (createError != null || intent == null) {
        _notify(
          emit,
          message: UserErrorMessage.from(
            createError ?? Exception('No pudimos iniciar el pago.'),
          ),
        );
        return;
      }
      if (intent.checkoutUrl.isNotEmpty) {
        await launchUrl(
          Uri.parse(intent.checkoutUrl),
          mode: LaunchMode.externalApplication,
        );
      }
      if (isClosed || emit.isDone) return;
      final poll = await _paymentsRepository.pollIntent(intent.id);
      if (isClosed || emit.isDone) return;
      poll.when(
        success: (finalIntent) {
          final message = finalIntent.isApproved
              ? 'Pago aprobado.'
              : finalIntent.isRejected
              ? 'Pago rechazado.'
              : 'Pago ${finalIntent.statusLabel.toLowerCase()}.';
          _notify(emit, message: message);
          if (finalIntent.isApproved && !isClosed) {
            add(CustomerOrderDetailStarted(event.orderId));
          }
        },
        failure: (error) =>
            _notify(emit, message: UserErrorMessage.from(error)),
      );
      return;
    }

    final result = await _repository.payOrder(
      orderId: event.orderId,
      paymentMethod: method,
      walletCardId: walletCardId,
      childWalletCardId: childWalletCardId,
    );
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (payment) async {
        if ((payment.checkoutUrl ?? '').isNotEmpty) {
          await launchUrl(
            Uri.parse(payment.checkoutUrl!),
            mode: LaunchMode.externalApplication,
          );
        }
        if (isClosed || emit.isDone) return;
        final paidNow = _isPaymentSucceeded(payment.paymentStatus);
        if (paidNow && (method == 'wallet' || method == 'KidsWallet')) {
          final refreshed = await _repository.customerOrder(event.orderId);
          if (isClosed || emit.isDone) return;
          var order = state.order;
          refreshed.when(success: (value) => order = value, failure: (_) {});
          if (order != null) {
            emit(
              state.copyWith(
                busy: false,
                order: order,
                notice: CustomerOrderNotice(
                  nonce: ++_noticeNonce,
                  showWalletReceipt: true,
                ),
              ),
            );
            return;
          }
        }
        final message = method == 'wallet' || method == 'KidsWallet'
            ? (payment.message ??
                  'Pago ${deliveryPaymentStatusLabel(payment.paymentStatus)}')
            : (payment.message ??
                  'Pedido actualizado: ${deliveryPaymentStatusLabel(payment.paymentStatus)}');
        _notify(emit, message: message);
        if (!isClosed) add(CustomerOrderDetailStarted(event.orderId));
      },
      failure: (error) async {
        _notify(emit, message: UserErrorMessage.from(error));
      },
    );
  }

  Future<void> _onNfc(
    CustomerOrderNfcRequested event,
    Emitter<CustomerOrdersState> emit,
  ) async {
    emit(state.copyWith(busy: true));
    final result = await _repository.createOrderNfcSession(
      orderId: event.orderId,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (session) => emit(
        state.copyWith(
          busy: false,
          notice: CustomerOrderNotice(
            nonce: ++_noticeNonce,
            nfcSession: session,
          ),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          notice: CustomerOrderNotice(nonce: ++_noticeNonce, nfcError: error),
        ),
      ),
    );
  }

  Future<void> _onTip(
    CustomerOrderTipRequested event,
    Emitter<CustomerOrdersState> emit,
  ) async {
    emit(state.copyWith(busy: true));
    final result = await _repository.addTip(
      orderId: event.orderId,
      amount: event.amount,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => _notify(emit, message: 'Propina enviada.'),
      failure: (error) => _notify(emit, message: UserErrorMessage.from(error)),
    );
  }

  Future<void> _onReturn(
    CustomerOrderReturnRequested event,
    Emitter<CustomerOrdersState> emit,
  ) async {
    emit(state.copyWith(busy: true));
    final result = await _repository.createReturn(
      orderId: event.orderId,
      reason: event.reason,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => _notify(emit, message: 'Devolucion registrada.'),
      failure: (error) => _notify(emit, message: UserErrorMessage.from(error)),
    );
  }

  Future<void> _onRate(
    CustomerOrderRateRequested event,
    Emitter<CustomerOrdersState> emit,
  ) async {
    emit(state.copyWith(busy: true));
    final result = await _repository.rateOrder(
      orderId: event.orderId,
      rating: event.rating,
      comment: event.comment,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => _notify(emit, message: 'Gracias por tu calificacion.'),
      failure: (error) => _notify(emit, message: UserErrorMessage.from(error)),
    );
  }

  void _notify(Emitter<CustomerOrdersState> emit, {required String message}) {
    if (isClosed || emit.isDone) return;
    emit(
      state.copyWith(
        busy: false,
        notice: CustomerOrderNotice(nonce: ++_noticeNonce, message: message),
      ),
    );
  }

  void _complete(Completer<void>? completer) {
    if (completer != null && !completer.isCompleted) completer.complete();
  }
}

bool _isPaymentSucceeded(String? status) {
  if (status == null || status.isEmpty) return false;
  final normalized = status.toLowerCase();
  return normalized == '3' ||
      normalized == 'paid' ||
      normalized == 'succeeded' ||
      normalized == 'completed';
}
