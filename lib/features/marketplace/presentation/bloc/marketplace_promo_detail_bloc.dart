import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/entities/marketplace_models.dart';
import '../../domain/repositories/marketplace_repository.dart';

sealed class MarketplacePromoDetailEvent {
  const MarketplacePromoDetailEvent();
}

final class MarketplacePromoDetailLoad extends MarketplacePromoDetailEvent {
  const MarketplacePromoDetailLoad(this.promotionId);

  final int promotionId;
}

final class MarketplacePromoDetailSetQuantity
    extends MarketplacePromoDetailEvent {
  const MarketplacePromoDetailSetQuantity(this.quantity);

  final int quantity;
}

final class MarketplacePromoDetailSetPaymentMethod
    extends MarketplacePromoDetailEvent {
  const MarketplacePromoDetailSetPaymentMethod(this.paymentMethod);

  final String paymentMethod;
}

final class MarketplacePromoDetailToggleFavorite
    extends MarketplacePromoDetailEvent {
  const MarketplacePromoDetailToggleFavorite();
}

final class MarketplacePromoDetailShare extends MarketplacePromoDetailEvent {
  const MarketplacePromoDetailShare();
}

final class MarketplacePromoDetailReserve extends MarketplacePromoDetailEvent {
  const MarketplacePromoDetailReserve({required this.date, this.time});

  final DateTime date;
  final String? time;
}

enum MarketplacePromoDetailStatus { initial, loading, loaded, failure }

class MarketplacePromoDetailState {
  const MarketplacePromoDetailState({
    this.status = MarketplacePromoDetailStatus.initial,
    this.promotionId = 0,
    this.promo,
    this.benefits,
    this.quantity = 1,
    this.paymentMethod = 'CIERVO',
    this.favoriteBusy = false,
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
    this.shareSeq = 0,
  });

  final MarketplacePromoDetailStatus status;
  final int promotionId;
  final MarketplacePromo? promo;
  final MarketplaceBenefits? benefits;
  final int quantity;
  final String paymentMethod;
  final bool favoriteBusy;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;
  final int shareSeq;

  MarketplacePromoDetailState copyWith({
    MarketplacePromoDetailStatus? status,
    int? promotionId,
    MarketplacePromo? promo,
    MarketplaceBenefits? benefits,
    int? quantity,
    String? paymentMethod,
    bool? favoriteBusy,
    String? errorMessage,
    String? notice,
    int? noticeSeq,
    int? shareSeq,
    bool clearError = false,
  }) => MarketplacePromoDetailState(
    status: status ?? this.status,
    promotionId: promotionId ?? this.promotionId,
    promo: promo ?? this.promo,
    benefits: benefits ?? this.benefits,
    quantity: quantity ?? this.quantity,
    paymentMethod: paymentMethod ?? this.paymentMethod,
    favoriteBusy: favoriteBusy ?? this.favoriteBusy,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    notice: notice ?? this.notice,
    noticeSeq: noticeSeq ?? this.noticeSeq,
    shareSeq: shareSeq ?? this.shareSeq,
  );
}

class MarketplacePromoDetailBloc
    extends Bloc<MarketplacePromoDetailEvent, MarketplacePromoDetailState> {
  MarketplacePromoDetailBloc(this._repository)
    : super(const MarketplacePromoDetailState()) {
    on<MarketplacePromoDetailLoad>(_onLoad);
    on<MarketplacePromoDetailSetQuantity>(
      _onQuantity,
      transformer: restartable(),
    );
    on<MarketplacePromoDetailSetPaymentMethod>(
      _onPaymentMethod,
      transformer: restartable(),
    );
    on<MarketplacePromoDetailToggleFavorite>(_onFavorite);
    on<MarketplacePromoDetailShare>(_onShare, transformer: droppable());
    on<MarketplacePromoDetailReserve>(_onReserve, transformer: droppable());
  }

  final MarketplaceRepository _repository;

  Future<void> _onLoad(
    MarketplacePromoDetailLoad event,
    Emitter<MarketplacePromoDetailState> emit,
  ) async {
    emit(
      state.copyWith(
        status: MarketplacePromoDetailStatus.loading,
        promotionId: event.promotionId,
        clearError: true,
      ),
    );
    final result = await _repository.promotion(event.promotionId);
    if (isClosed || emit.isDone) return;
    MarketplacePromo? promo;
    String? error;
    result.when(
      success: (value) => promo = value,
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    final loaded = promo;
    if (loaded == null) {
      emit(
        state.copyWith(
          status: MarketplacePromoDetailStatus.failure,
          errorMessage: error ?? 'Intenta de nuevo.',
        ),
      );
      return;
    }
    emit(state.copyWith(promo: loaded));
    await _repository.recordView(loaded.id);
    if (isClosed || emit.isDone) return;
    await _repository.recordClick(loaded.id);
    if (isClosed || emit.isDone) return;
    await _refreshBenefits(emit);
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(status: MarketplacePromoDetailStatus.loaded));
  }

  Future<void> _onQuantity(
    MarketplacePromoDetailSetQuantity event,
    Emitter<MarketplacePromoDetailState> emit,
  ) async {
    emit(state.copyWith(quantity: event.quantity.clamp(1, 100)));
    await _refreshBenefits(emit);
  }

  Future<void> _onPaymentMethod(
    MarketplacePromoDetailSetPaymentMethod event,
    Emitter<MarketplacePromoDetailState> emit,
  ) async {
    emit(state.copyWith(paymentMethod: event.paymentMethod));
    await _refreshBenefits(emit);
  }

  Future<void> _refreshBenefits(
    Emitter<MarketplacePromoDetailState> emit,
  ) async {
    final promo = state.promo;
    if (promo == null) return;
    final result = await _repository.calculateBenefits(
      promotionId: promo.id,
      quantity: state.quantity,
      paymentMethod: state.paymentMethod,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (benefits) => emit(state.copyWith(benefits: benefits)),
      failure: (_) {},
    );
  }

  Future<void> _onFavorite(
    MarketplacePromoDetailToggleFavorite event,
    Emitter<MarketplacePromoDetailState> emit,
  ) async {
    final promo = state.promo;
    if (promo == null || state.favoriteBusy) return;
    emit(state.copyWith(favoriteBusy: true));
    final result = promo.isFavorite
        ? await _repository.removeFavorite(promo.id)
        : await _repository.addFavorite(promo.id);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          favoriteBusy: false,
          promo: promo.copyWith(isFavorite: !promo.isFavorite),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          favoriteBusy: false,
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onShare(
    MarketplacePromoDetailShare event,
    Emitter<MarketplacePromoDetailState> emit,
  ) async {
    final promo = state.promo;
    if (promo == null) return;
    await _repository.recordShare(promo.id);
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(shareSeq: state.shareSeq + 1));
  }

  Future<void> _onReserve(
    MarketplacePromoDetailReserve event,
    Emitter<MarketplacePromoDetailState> emit,
  ) async {
    final promo = state.promo;
    if (promo == null) return;
    final result = await _repository.createReservation(
      promotionId: promo.id,
      date: event.date,
      time: event.time,
      people: state.quantity.clamp(1, 20),
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(notice: 'Reserva creada.', noticeSeq: state.noticeSeq + 1),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
