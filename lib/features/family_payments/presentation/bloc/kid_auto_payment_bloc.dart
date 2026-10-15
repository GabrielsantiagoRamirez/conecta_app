import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/kid_parental_rules.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class KidAutoPaymentEvent {
  const KidAutoPaymentEvent();
}

final class KidAutoPaymentStarted extends KidAutoPaymentEvent {
  const KidAutoPaymentStarted();
}

final class KidAutoPaymentSaveRequested extends KidAutoPaymentEvent {
  const KidAutoPaymentSaveRequested({
    required this.enabled,
    required this.maxAutomaticAmount,
  });

  final bool enabled;
  final double? maxAutomaticAmount;
}

enum KidAutoPaymentStatus { initial, loading, ready, failure }

class KidAutoPaymentState {
  const KidAutoPaymentState({
    this.status = KidAutoPaymentStatus.initial,
    this.saving = false,
    this.enabled = false,
    this.maxAutomaticAmount,
    this.formNonce = 0,
    this.errorMessage,
    this.notice,
    this.noticeNonce = 0,
  });

  final KidAutoPaymentStatus status;
  final bool saving;
  final bool enabled;
  final double? maxAutomaticAmount;
  final int formNonce;
  final String? errorMessage;
  final String? notice;
  final int noticeNonce;

  KidAutoPaymentState copyWith({
    KidAutoPaymentStatus? status,
    bool? saving,
    bool? enabled,
    double? maxAutomaticAmount,
    int? formNonce,
    String? errorMessage,
    String? notice,
    int? noticeNonce,
    bool clearAmount = false,
    bool clearError = false,
    bool clearNotice = false,
  }) {
    return KidAutoPaymentState(
      status: status ?? this.status,
      saving: saving ?? this.saving,
      enabled: enabled ?? this.enabled,
      maxAutomaticAmount: clearAmount
          ? null
          : maxAutomaticAmount ?? this.maxAutomaticAmount,
      formNonce: formNonce ?? this.formNonce,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeNonce: noticeNonce ?? this.noticeNonce,
    );
  }
}

class KidAutoPaymentBloc
    extends Bloc<KidAutoPaymentEvent, KidAutoPaymentState> {
  KidAutoPaymentBloc(this._repository, this.kidId)
    : super(const KidAutoPaymentState()) {
    on<KidAutoPaymentStarted>(_onStarted);
    on<KidAutoPaymentSaveRequested>(_onSave, transformer: droppable());
  }

  final FamilyPaymentsRepository _repository;
  final String kidId;

  Future<void> _onStarted(
    KidAutoPaymentStarted event,
    Emitter<KidAutoPaymentState> emit,
  ) async {
    emit(
      state.copyWith(
        status: KidAutoPaymentStatus.loading,
        clearError: true,
        clearNotice: true,
      ),
    );
    final result = await _repository.kidAutoPayment(kidId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            status: KidAutoPaymentStatus.ready,
            saving: false,
            enabled: value.enabled,
            maxAutomaticAmount: value.maxAutomaticAmount,
            clearAmount: value.maxAutomaticAmount == null,
            formNonce: state.formNonce + 1,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            status: KidAutoPaymentStatus.failure,
            saving: false,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
    }
  }

  Future<void> _onSave(
    KidAutoPaymentSaveRequested event,
    Emitter<KidAutoPaymentState> emit,
  ) async {
    emit(state.copyWith(saving: true, clearNotice: true));
    final result = await _repository.saveKidAutoPayment(
      kidId: kidId,
      rules: KidAutoPaymentRules(
        enabled: event.enabled,
        maxAutomaticAmount: event.maxAutomaticAmount,
      ),
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success():
        emit(
          state.copyWith(
            saving: false,
            notice: 'Pago automático actualizado.',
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
