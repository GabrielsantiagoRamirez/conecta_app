import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/staff_orders_repository.dart';
import '../../domain/staff_order.dart';

sealed class StaffOrdersEvent {
  const StaffOrdersEvent();
}

final class StaffOrdersStarted extends StaffOrdersEvent {
  const StaffOrdersStarted({required this.businessId, this.status = 'pending'});

  final int businessId;
  final String status;
}

final class StaffOrderDetailStarted extends StaffOrdersEvent {
  const StaffOrderDetailStarted({
    required this.businessId,
    required this.orderId,
  });

  final int businessId;
  final String orderId;
}

final class StaffOrderUpdateStatus extends StaffOrdersEvent {
  const StaffOrderUpdateStatus(this.status);

  final String status;
}

enum StaffOrdersStatus { initial, loading, loaded, failure }

class StaffOrdersState {
  const StaffOrdersState({
    this.status = StaffOrdersStatus.initial,
    this.filter = 'pending',
    this.orders = const [],
    this.order,
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
    this.acting = false,
    this.businessId = 0,
    this.orderId = '',
  });

  final StaffOrdersStatus status;
  final String filter;
  final List<StaffOrder> orders;
  final StaffOrder? order;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;
  final bool acting;
  final int businessId;
  final String orderId;

  StaffOrdersState copyWith({
    StaffOrdersStatus? status,
    String? filter,
    List<StaffOrder>? orders,
    StaffOrder? order,
    String? errorMessage,
    String? notice,
    int? noticeSeq,
    bool? acting,
    int? businessId,
    String? orderId,
    bool clearError = false,
  }) {
    return StaffOrdersState(
      status: status ?? this.status,
      filter: filter ?? this.filter,
      orders: orders ?? this.orders,
      order: order ?? this.order,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
      acting: acting ?? this.acting,
      businessId: businessId ?? this.businessId,
      orderId: orderId ?? this.orderId,
    );
  }
}

class StaffOrdersBloc extends Bloc<StaffOrdersEvent, StaffOrdersState> {
  StaffOrdersBloc(this._repository) : super(const StaffOrdersState()) {
    on<StaffOrdersStarted>(_onList);
    on<StaffOrderDetailStarted>(_onDetail);
    on<StaffOrderUpdateStatus>(_onUpdate, transformer: droppable());
  }

  final StaffOrdersRepository _repository;

  Future<void> _onList(
    StaffOrdersStarted event,
    Emitter<StaffOrdersState> emit,
  ) async {
    emit(
      state.copyWith(
        status: StaffOrdersStatus.loading,
        filter: event.status,
        businessId: event.businessId,
        clearError: true,
      ),
    );
    final result = await _repository.orders(
      businessId: event.businessId,
      status: event.status,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(
        state.copyWith(status: StaffOrdersStatus.loaded, orders: value),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: StaffOrdersStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onDetail(
    StaffOrderDetailStarted event,
    Emitter<StaffOrdersState> emit,
  ) async {
    emit(
      state.copyWith(
        status: StaffOrdersStatus.loading,
        businessId: event.businessId,
        orderId: event.orderId,
        clearError: true,
      ),
    );
    final result = await _repository.order(
      businessId: event.businessId,
      orderId: event.orderId,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (order) => emit(
        state.copyWith(status: StaffOrdersStatus.loaded, order: order),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: StaffOrdersStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onUpdate(
    StaffOrderUpdateStatus event,
    Emitter<StaffOrdersState> emit,
  ) async {
    emit(state.copyWith(acting: true));
    final result = await _repository.updateStatus(
      businessId: state.businessId,
      orderId: state.orderId,
      status: event.status,
      notes: 'Actualizado desde app movil staff',
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (order) => emit(
        state.copyWith(acting: false, order: order),
      ),
      failure: (error) => emit(
        state.copyWith(
          acting: false,
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
