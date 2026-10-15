import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/family_payment_record.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class FamilyPaymentDetailEvent {
  const FamilyPaymentDetailEvent();
}

final class FamilyPaymentDetailLoad extends FamilyPaymentDetailEvent {
  const FamilyPaymentDetailLoad();
}

enum FamilyPaymentDetailStatus { initial, loading, ready, failure }

class FamilyPaymentDetailState {
  const FamilyPaymentDetailState({
    this.status = FamilyPaymentDetailStatus.initial,
    this.payment,
    this.errorMessage,
  });

  final FamilyPaymentDetailStatus status;
  final FamilyPaymentDetail? payment;
  final String? errorMessage;

  FamilyPaymentDetailState copyWith({
    FamilyPaymentDetailStatus? status,
    FamilyPaymentDetail? payment,
    String? errorMessage,
    bool clearError = false,
  }) {
    return FamilyPaymentDetailState(
      status: status ?? this.status,
      payment: payment ?? this.payment,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class FamilyPaymentDetailBloc
    extends Bloc<FamilyPaymentDetailEvent, FamilyPaymentDetailState> {
  FamilyPaymentDetailBloc(this._repository, this.paymentId)
    : super(const FamilyPaymentDetailState()) {
    on<FamilyPaymentDetailLoad>(_onLoad, transformer: restartable());
  }

  final FamilyPaymentsRepository _repository;
  final String paymentId;

  Future<void> _onLoad(
    FamilyPaymentDetailLoad event,
    Emitter<FamilyPaymentDetailState> emit,
  ) async {
    emit(
      state.copyWith(
        status: FamilyPaymentDetailStatus.loading,
        clearError: true,
      ),
    );
    final result = await _repository.paymentDetail(paymentId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            status: FamilyPaymentDetailStatus.ready,
            payment: value,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            status: FamilyPaymentDetailStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
    }
  }
}
