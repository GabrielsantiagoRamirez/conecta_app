import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/kid_parental_rules.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class KidLimitsEvent {
  const KidLimitsEvent();
}

final class KidLimitsStarted extends KidLimitsEvent {
  const KidLimitsStarted();
}

final class KidLimitsSaveRequested extends KidLimitsEvent {
  const KidLimitsSaveRequested({
    required this.perPurchaseLimit,
    required this.dailyLimit,
    required this.monthlyLimit,
  });

  final double? perPurchaseLimit;
  final double? dailyLimit;
  final double? monthlyLimit;
}

enum KidLimitsStatus { initial, loading, ready, failure }

class KidLimitsState {
  const KidLimitsState({
    this.status = KidLimitsStatus.initial,
    this.saving = false,
    this.limits = const KidSpendingLimits(),
    this.formNonce = 0,
    this.errorMessage,
    this.notice,
    this.noticeNonce = 0,
  });

  final KidLimitsStatus status;
  final bool saving;
  final KidSpendingLimits limits;
  final int formNonce;
  final String? errorMessage;
  final String? notice;
  final int noticeNonce;

  KidLimitsState copyWith({
    KidLimitsStatus? status,
    bool? saving,
    KidSpendingLimits? limits,
    int? formNonce,
    String? errorMessage,
    String? notice,
    int? noticeNonce,
    bool clearError = false,
    bool clearNotice = false,
  }) {
    return KidLimitsState(
      status: status ?? this.status,
      saving: saving ?? this.saving,
      limits: limits ?? this.limits,
      formNonce: formNonce ?? this.formNonce,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeNonce: noticeNonce ?? this.noticeNonce,
    );
  }
}

class KidLimitsBloc extends Bloc<KidLimitsEvent, KidLimitsState> {
  KidLimitsBloc(this._repository, this.kidId) : super(const KidLimitsState()) {
    on<KidLimitsStarted>(_onStarted);
    on<KidLimitsSaveRequested>(_onSave, transformer: droppable());
  }

  final FamilyPaymentsRepository _repository;
  final String kidId;

  Future<void> _onStarted(
    KidLimitsStarted event,
    Emitter<KidLimitsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: KidLimitsStatus.loading,
        clearError: true,
        clearNotice: true,
      ),
    );
    final result = await _repository.kidLimits(kidId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            status: KidLimitsStatus.ready,
            saving: false,
            limits: value,
            formNonce: state.formNonce + 1,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            status: KidLimitsStatus.failure,
            saving: false,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
    }
  }

  Future<void> _onSave(
    KidLimitsSaveRequested event,
    Emitter<KidLimitsState> emit,
  ) async {
    emit(state.copyWith(saving: true, clearNotice: true));
    final result = await _repository.saveKidLimits(
      kidId: kidId,
      limits: KidSpendingLimits(
        perPurchaseLimit: event.perPurchaseLimit,
        dailyLimit: event.dailyLimit,
        monthlyLimit: event.monthlyLimit,
      ),
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success():
        emit(
          state.copyWith(
            saving: false,
            notice: 'Límites actualizados.',
            noticeNonce: state.noticeNonce + 1,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            saving: false,
            notice: UserErrorMessage.from(error),
            noticeNonce: state.noticeNonce + 1,
          ),
        );
    }
  }
}
