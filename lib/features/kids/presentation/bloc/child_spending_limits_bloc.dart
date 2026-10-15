import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/repositories/kids_repository.dart';

sealed class ChildSpendingLimitsEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class ChildSpendingLimitsStarted extends ChildSpendingLimitsEvent {}

final class ChildSpendingLimitsSave extends ChildSpendingLimitsEvent {
  ChildSpendingLimitsSave({
    required this.daily,
    required this.weekly,
    required this.monthly,
  });

  final String daily;
  final String weekly;
  final String monthly;
}

enum ChildSpendingLimitsStatus { initial, loading, ready, failure }

class ChildSpendingLimitsState {
  const ChildSpendingLimitsState({
    this.status = ChildSpendingLimitsStatus.initial,
    this.saving = false,
    this.limits,
    this.errorMessage,
    this.actionMessage,
    this.loadId = 0,
    this.effectId = 0,
  });

  final ChildSpendingLimitsStatus status;
  final bool saving;
  final Map<String, dynamic>? limits;
  final String? errorMessage;
  final String? actionMessage;
  final int loadId;
  final int effectId;

  ChildSpendingLimitsState copyWith({
    ChildSpendingLimitsStatus? status,
    bool? saving,
    Map<String, dynamic>? limits,
    String? errorMessage,
    bool clearError = false,
    String? actionMessage,
    bool clearAction = false,
    int? loadId,
    int? effectId,
  }) {
    return ChildSpendingLimitsState(
      status: status ?? this.status,
      saving: saving ?? this.saving,
      limits: limits ?? this.limits,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      actionMessage: clearAction ? null : actionMessage ?? this.actionMessage,
      loadId: loadId ?? this.loadId,
      effectId: effectId ?? this.effectId,
    );
  }
}

class ChildSpendingLimitsBloc
    extends Bloc<ChildSpendingLimitsEvent, ChildSpendingLimitsState> {
  ChildSpendingLimitsBloc(this._repository, {required this.childId})
    : super(const ChildSpendingLimitsState()) {
    on<ChildSpendingLimitsStarted>(_onStarted, transformer: restartable());
    on<ChildSpendingLimitsSave>(_onSave, transformer: droppable());
  }

  final KidsRepository _repository;
  final String childId;

  Future<void> run(ChildSpendingLimitsEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onStarted(
    ChildSpendingLimitsStarted event,
    Emitter<ChildSpendingLimitsState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          status: ChildSpendingLimitsStatus.loading,
          clearError: true,
        ),
      );
      final result = await _repository.spendingLimits(childId);
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            state.copyWith(
              status: ChildSpendingLimitsStatus.ready,
              saving: false,
              limits: value,
              clearError: true,
              loadId: state.loadId + 1,
            ),
          );
        case Failure(:final error):
          emit(
            state.copyWith(
              status: ChildSpendingLimitsStatus.failure,
              saving: false,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _onSave(
    ChildSpendingLimitsSave event,
    Emitter<ChildSpendingLimitsState> emit,
  ) async {
    try {
      emit(state.copyWith(saving: true, clearAction: true));
      final result = await _repository.updateSpendingLimits(childId, {
        'dailyLimit': double.tryParse(event.daily.replaceAll(',', '.')),
        'weeklyLimit': double.tryParse(event.weekly.replaceAll(',', '.')),
        'monthlyLimit': double.tryParse(event.monthly.replaceAll(',', '.')),
      });
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          emit(
            state.copyWith(
              saving: false,
              actionMessage: 'Límites actualizados.',
              effectId: state.effectId + 1,
            ),
          );
        case Failure(:final error):
          emit(
            state.copyWith(
              saving: false,
              actionMessage: UserErrorMessage.from(error),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  void _finish(ChildSpendingLimitsEvent event) {
    if (!event.completer.isCompleted) event.completer.complete(null);
  }
}
