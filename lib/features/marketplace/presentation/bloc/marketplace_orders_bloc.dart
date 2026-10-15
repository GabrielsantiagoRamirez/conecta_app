import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/entities/marketplace_models.dart';
import '../../domain/repositories/marketplace_repository.dart';

sealed class MarketplaceOrdersEvent {
  const MarketplaceOrdersEvent();
}

final class MarketplaceOrdersLoad extends MarketplaceOrdersEvent {
  const MarketplaceOrdersLoad();
}

final class MarketplaceOrdersCancel extends MarketplaceOrdersEvent {
  const MarketplaceOrdersCancel(this.orderId);

  final int orderId;
}

enum MarketplaceOrdersStatus { initial, loading, loaded, empty, failure }

class MarketplaceOrdersState {
  const MarketplaceOrdersState({
    this.status = MarketplaceOrdersStatus.initial,
    this.orders = const [],
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
  });

  final MarketplaceOrdersStatus status;
  final List<MarketplaceOrder> orders;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;

  MarketplaceOrdersState copyWith({
    MarketplaceOrdersStatus? status,
    List<MarketplaceOrder>? orders,
    String? errorMessage,
    String? notice,
    int? noticeSeq,
    bool clearError = false,
  }) => MarketplaceOrdersState(
    status: status ?? this.status,
    orders: orders ?? this.orders,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    notice: notice ?? this.notice,
    noticeSeq: noticeSeq ?? this.noticeSeq,
  );
}

class MarketplaceOrdersBloc
    extends Bloc<MarketplaceOrdersEvent, MarketplaceOrdersState> {
  MarketplaceOrdersBloc(this._repository)
    : super(const MarketplaceOrdersState()) {
    on<MarketplaceOrdersLoad>(_onLoad);
    on<MarketplaceOrdersCancel>(_onCancel, transformer: droppable());
  }

  final MarketplaceRepository _repository;

  Future<void> _onLoad(
    MarketplaceOrdersLoad event,
    Emitter<MarketplaceOrdersState> emit,
  ) async {
    emit(
      state.copyWith(status: MarketplaceOrdersStatus.loading, clearError: true),
    );
    final result = await _repository.orders();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (orders) => emit(
        state.copyWith(
          status: orders.isEmpty
              ? MarketplaceOrdersStatus.empty
              : MarketplaceOrdersStatus.loaded,
          orders: orders,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: MarketplaceOrdersStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onCancel(
    MarketplaceOrdersCancel event,
    Emitter<MarketplaceOrdersState> emit,
  ) async {
    final result = await _repository.cancelOrder(event.orderId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => add(const MarketplaceOrdersLoad()),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
