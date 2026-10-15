import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/payment_history_item.dart';
import '../../domain/repositories/payments_repository.dart';

sealed class PaymentsHistoryEvent {
  const PaymentsHistoryEvent();
}

final class PaymentsHistoryLoad extends PaymentsHistoryEvent {
  const PaymentsHistoryLoad();
}

enum PaymentsHistoryStatus { initial, loading, ready, failure }

class PaymentsHistoryState {
  const PaymentsHistoryState({
    this.status = PaymentsHistoryStatus.initial,
    this.items = const [],
    this.errorMessage,
  });

  final PaymentsHistoryStatus status;
  final List<PaymentHistoryItem> items;
  final String? errorMessage;

  PaymentsHistoryState copyWith({
    PaymentsHistoryStatus? status,
    List<PaymentHistoryItem>? items,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PaymentsHistoryState(
      status: status ?? this.status,
      items: items ?? this.items,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class PaymentsHistoryBloc
    extends Bloc<PaymentsHistoryEvent, PaymentsHistoryState> {
  PaymentsHistoryBloc(this._repository) : super(const PaymentsHistoryState()) {
    on<PaymentsHistoryLoad>(_onLoad, transformer: restartable());
  }

  final PaymentsRepository _repository;

  Future<void> _onLoad(
    PaymentsHistoryLoad event,
    Emitter<PaymentsHistoryState> emit,
  ) async {
    emit(
      state.copyWith(status: PaymentsHistoryStatus.loading, clearError: true),
    );
    final result = await _repository.myPayments();
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(status: PaymentsHistoryStatus.ready, items: value));
      case Failure(:final error):
        emit(
          state.copyWith(
            status: PaymentsHistoryStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
    }
  }
}
