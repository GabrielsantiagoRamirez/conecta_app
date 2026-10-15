import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/pending_parent_payment.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class ParentPaymentApprovalEvent {
  const ParentPaymentApprovalEvent();
}

final class ParentPaymentApprovalLoad extends ParentPaymentApprovalEvent {
  const ParentPaymentApprovalLoad();
}

final class ParentPaymentApprovalApproveRequested
    extends ParentPaymentApprovalEvent {
  const ParentPaymentApprovalApproveRequested();
}

final class ParentPaymentApprovalRejectRequested
    extends ParentPaymentApprovalEvent {
  const ParentPaymentApprovalRejectRequested({this.reason});

  final String? reason;
}

enum ParentPaymentApprovalStatus { initial, loading, ready, failure }

class ParentPaymentApprovalState {
  const ParentPaymentApprovalState({
    this.status = ParentPaymentApprovalStatus.initial,
    this.payment,
    this.acting = false,
    this.errorMessage,
    this.notice,
    this.noticeNonce = 0,
    this.completed = false,
  });

  final ParentPaymentApprovalStatus status;
  final PendingParentPayment? payment;
  final bool acting;
  final String? errorMessage;
  final String? notice;
  final int noticeNonce;
  final bool completed;

  ParentPaymentApprovalState copyWith({
    ParentPaymentApprovalStatus? status,
    PendingParentPayment? payment,
    bool? acting,
    String? errorMessage,
    String? notice,
    int? noticeNonce,
    bool? completed,
    bool clearError = false,
  }) {
    return ParentPaymentApprovalState(
      status: status ?? this.status,
      payment: payment ?? this.payment,
      acting: acting ?? this.acting,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: notice ?? this.notice,
      noticeNonce: noticeNonce ?? this.noticeNonce,
      completed: completed ?? this.completed,
    );
  }
}

class ParentPaymentApprovalBloc
    extends Bloc<ParentPaymentApprovalEvent, ParentPaymentApprovalState> {
  ParentPaymentApprovalBloc(this._repository, this.paymentId)
    : super(const ParentPaymentApprovalState()) {
    on<ParentPaymentApprovalLoad>(_onLoad);
    on<ParentPaymentApprovalApproveRequested>(
      _onApprove,
      transformer: droppable(),
    );
    on<ParentPaymentApprovalRejectRequested>(
      _onReject,
      transformer: droppable(),
    );
  }

  final FamilyPaymentsRepository _repository;
  final String paymentId;

  Future<void> _onLoad(
    ParentPaymentApprovalLoad event,
    Emitter<ParentPaymentApprovalState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ParentPaymentApprovalStatus.loading,
        acting: false,
        clearError: true,
      ),
    );
    final result = await _repository.pendingParentPayment(paymentId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            status: ParentPaymentApprovalStatus.ready,
            payment: value,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            status: ParentPaymentApprovalStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
    }
  }

  Future<void> _onApprove(
    ParentPaymentApprovalApproveRequested event,
    Emitter<ParentPaymentApprovalState> emit,
  ) async {
    emit(state.copyWith(acting: true, completed: false));
    final result = await _repository.approvePayment(paymentId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success():
        emit(
          state.copyWith(
            acting: false,
            notice: 'Pago aprobado.',
            noticeNonce: state.noticeNonce + 1,
            completed: true,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            acting: false,
            notice: UserErrorMessage.from(error),
            noticeNonce: state.noticeNonce + 1,
            completed: false,
          ),
        );
    }
  }

  Future<void> _onReject(
    ParentPaymentApprovalRejectRequested event,
    Emitter<ParentPaymentApprovalState> emit,
  ) async {
    emit(state.copyWith(acting: true, completed: false));
    final result = await _repository.rejectPayment(
      paymentId,
      reason: event.reason,
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success():
        emit(
          state.copyWith(
            acting: false,
            notice: 'Pago rechazado.',
            noticeNonce: state.noticeNonce + 1,
            completed: true,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            acting: false,
            notice: UserErrorMessage.from(error),
            noticeNonce: state.noticeNonce + 1,
            completed: false,
          ),
        );
    }
  }
}
