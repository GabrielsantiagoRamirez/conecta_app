import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/family_payment_record.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class ParentPaymentHistoryEvent {
  const ParentPaymentHistoryEvent();
}

final class ParentPaymentHistoryLoad extends ParentPaymentHistoryEvent {
  const ParentPaymentHistoryLoad({
    this.from,
    this.to,
    this.kidId,
    this.status,
    this.merchantQuery = '',
    this.cardId,
  });

  final DateTime? from;
  final DateTime? to;
  final String? kidId;
  final String? status;
  final String merchantQuery;
  final String? cardId;
}

enum ParentPaymentHistoryStatus { initial, loading, ready, failure }

class ParentPaymentHistoryState {
  const ParentPaymentHistoryState({
    this.status = ParentPaymentHistoryStatus.initial,
    this.payments = const [],
    this.errorMessage,
  });

  final ParentPaymentHistoryStatus status;
  final List<FamilyPaymentRecord> payments;
  final String? errorMessage;

  ParentPaymentHistoryState copyWith({
    ParentPaymentHistoryStatus? status,
    List<FamilyPaymentRecord>? payments,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ParentPaymentHistoryState(
      status: status ?? this.status,
      payments: payments ?? this.payments,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class ParentPaymentHistoryBloc
    extends Bloc<ParentPaymentHistoryEvent, ParentPaymentHistoryState> {
  ParentPaymentHistoryBloc(this._repository)
    : super(const ParentPaymentHistoryState()) {
    on<ParentPaymentHistoryLoad>(_onLoad, transformer: restartable());
  }

  final FamilyPaymentsRepository _repository;

  Future<void> _onLoad(
    ParentPaymentHistoryLoad event,
    Emitter<ParentPaymentHistoryState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ParentPaymentHistoryStatus.loading,
        clearError: true,
      ),
    );
    final result = await _repository.parentPayments(
      from: event.from,
      to: event.to,
      kidId: event.kidId,
      status: event.status,
      merchantQuery: event.merchantQuery,
      cardId: event.cardId,
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            status: ParentPaymentHistoryStatus.ready,
            payments: value,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            status: ParentPaymentHistoryStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
    }
  }
}

sealed class KidPaymentHistoryEvent {
  const KidPaymentHistoryEvent();
}

final class KidPaymentHistoryLoad extends KidPaymentHistoryEvent {
  const KidPaymentHistoryLoad();
}

enum KidPaymentHistoryStatus { initial, loading, ready, failure }

class KidPaymentHistoryState {
  const KidPaymentHistoryState({
    this.status = KidPaymentHistoryStatus.initial,
    this.payments = const [],
    this.errorMessage,
  });

  final KidPaymentHistoryStatus status;
  final List<FamilyPaymentRecord> payments;
  final String? errorMessage;

  KidPaymentHistoryState copyWith({
    KidPaymentHistoryStatus? status,
    List<FamilyPaymentRecord>? payments,
    String? errorMessage,
    bool clearError = false,
  }) {
    return KidPaymentHistoryState(
      status: status ?? this.status,
      payments: payments ?? this.payments,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class KidPaymentHistoryBloc
    extends Bloc<KidPaymentHistoryEvent, KidPaymentHistoryState> {
  KidPaymentHistoryBloc(this._repository, this.kidId)
    : super(const KidPaymentHistoryState()) {
    on<KidPaymentHistoryLoad>(_onLoad, transformer: restartable());
  }

  final FamilyPaymentsRepository _repository;
  final String kidId;

  Future<void> _onLoad(
    KidPaymentHistoryLoad event,
    Emitter<KidPaymentHistoryState> emit,
  ) async {
    emit(
      state.copyWith(status: KidPaymentHistoryStatus.loading, clearError: true),
    );
    final result = await _repository.kidPayments(kidId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            status: KidPaymentHistoryStatus.ready,
            payments: value,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            status: KidPaymentHistoryStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
    }
  }
}
