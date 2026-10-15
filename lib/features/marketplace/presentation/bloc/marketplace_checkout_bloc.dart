import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/entities/marketplace_models.dart';
import '../../domain/repositories/marketplace_repository.dart';

sealed class MarketplaceCheckoutEvent {
  const MarketplaceCheckoutEvent();
}

final class MarketplaceCheckoutLoad extends MarketplaceCheckoutEvent {
  const MarketplaceCheckoutLoad({
    required this.promotionId,
    required this.quantity,
    required this.paymentMethod,
  });

  final int promotionId;
  final int quantity;
  final String paymentMethod;
}

final class MarketplaceCheckoutSetQuantity extends MarketplaceCheckoutEvent {
  const MarketplaceCheckoutSetQuantity(this.quantity);

  final int quantity;
}

final class MarketplaceCheckoutSetPaymentMethod
    extends MarketplaceCheckoutEvent {
  const MarketplaceCheckoutSetPaymentMethod(this.paymentMethod);

  final String paymentMethod;
}

final class MarketplaceCheckoutSubmit extends MarketplaceCheckoutEvent {
  const MarketplaceCheckoutSubmit();
}

enum MarketplaceCheckoutStatus { initial, loading, loaded, failure }

class MarketplaceCheckoutState {
  const MarketplaceCheckoutState({
    this.status = MarketplaceCheckoutStatus.initial,
    this.promotionId = 0,
    this.promo,
    this.benefits,
    this.quantity = 1,
    this.paymentMethod = 'CIERVO',
    this.submitting = false,
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
    this.order,
  });

  final MarketplaceCheckoutStatus status;
  final int promotionId;
  final MarketplacePromo? promo;
  final MarketplaceBenefits? benefits;
  final int quantity;
  final String paymentMethod;
  final bool submitting;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;
  final MarketplaceOrder? order;

  MarketplaceCheckoutState copyWith({
    MarketplaceCheckoutStatus? status,
    int? promotionId,
    MarketplacePromo? promo,
    MarketplaceBenefits? benefits,
    int? quantity,
    String? paymentMethod,
    bool? submitting,
    String? errorMessage,
    String? notice,
    int? noticeSeq,
    MarketplaceOrder? order,
    bool clearError = false,
    bool clearOrder = false,
  }) => MarketplaceCheckoutState(
    status: status ?? this.status,
    promotionId: promotionId ?? this.promotionId,
    promo: promo ?? this.promo,
    benefits: benefits ?? this.benefits,
    quantity: quantity ?? this.quantity,
    paymentMethod: paymentMethod ?? this.paymentMethod,
    submitting: submitting ?? this.submitting,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    notice: notice ?? this.notice,
    noticeSeq: noticeSeq ?? this.noticeSeq,
    order: clearOrder ? null : order ?? this.order,
  );
}

class MarketplaceCheckoutBloc
    extends Bloc<MarketplaceCheckoutEvent, MarketplaceCheckoutState> {
  MarketplaceCheckoutBloc(this._repository)
    : super(const MarketplaceCheckoutState()) {
    on<MarketplaceCheckoutLoad>(_onLoad);
    on<MarketplaceCheckoutSetQuantity>(_onQuantity, transformer: restartable());
    on<MarketplaceCheckoutSetPaymentMethod>(
      _onPaymentMethod,
      transformer: restartable(),
    );
    on<MarketplaceCheckoutSubmit>(_onSubmit, transformer: droppable());
  }

  final MarketplaceRepository _repository;

  Future<void> _onLoad(
    MarketplaceCheckoutLoad event,
    Emitter<MarketplaceCheckoutState> emit,
  ) async {
    emit(
      state.copyWith(
        status: MarketplaceCheckoutStatus.loading,
        promotionId: event.promotionId,
        quantity: event.quantity.clamp(1, 100),
        paymentMethod: event.paymentMethod,
        clearError: true,
        clearOrder: true,
      ),
    );
    final promoResult = await _repository.promotion(event.promotionId);
    if (isClosed || emit.isDone) return;
    MarketplacePromo? promo;
    String? error;
    promoResult.when(
      success: (value) => promo = value,
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    if (promo == null) {
      emit(
        state.copyWith(
          status: MarketplaceCheckoutStatus.failure,
          errorMessage: error ?? 'Intenta de nuevo.',
        ),
      );
      return;
    }
    emit(state.copyWith(promo: promo));
    await _refreshBenefits(emit);
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(status: MarketplaceCheckoutStatus.loaded));
  }

  Future<void> _onQuantity(
    MarketplaceCheckoutSetQuantity event,
    Emitter<MarketplaceCheckoutState> emit,
  ) async {
    emit(state.copyWith(quantity: event.quantity.clamp(1, 100)));
    await _refreshBenefits(emit);
  }

  Future<void> _onPaymentMethod(
    MarketplaceCheckoutSetPaymentMethod event,
    Emitter<MarketplaceCheckoutState> emit,
  ) async {
    emit(state.copyWith(paymentMethod: event.paymentMethod));
    await _refreshBenefits(emit);
  }

  Future<void> _refreshBenefits(
    Emitter<MarketplaceCheckoutState> emit,
  ) async {
    if (state.promo == null) return;
    final result = await _repository.calculateBenefits(
      promotionId: state.promotionId,
      quantity: state.quantity,
      paymentMethod: state.paymentMethod,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (benefits) => emit(state.copyWith(benefits: benefits)),
      failure: (_) {},
    );
  }

  Future<void> _onSubmit(
    MarketplaceCheckoutSubmit event,
    Emitter<MarketplaceCheckoutState> emit,
  ) async {
    if (state.submitting || state.promo == null) return;
    emit(state.copyWith(submitting: true, clearOrder: true));
    final result = await _repository.checkout(
      promotionId: state.promotionId,
      quantity: state.quantity,
      paymentMethod: state.paymentMethod,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (order) => emit(
        state.copyWith(
          submitting: false,
          order: order,
          notice: 'Pedido #${order.id} · ${order.status}',
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          submitting: false,
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
