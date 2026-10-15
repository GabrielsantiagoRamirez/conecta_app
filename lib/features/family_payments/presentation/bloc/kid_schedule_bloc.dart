import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/kid_parental_rules.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class KidScheduleEvent {
  const KidScheduleEvent();
}

final class KidScheduleStarted extends KidScheduleEvent {
  const KidScheduleStarted();
}

final class KidScheduleSaveRequested extends KidScheduleEvent {
  const KidScheduleSaveRequested({
    required this.startTime,
    required this.endTime,
    required this.allowedDays,
  });

  final String startTime;
  final String endTime;
  final List<int> allowedDays;
}

enum KidScheduleStatus { initial, loading, ready, failure }

class KidScheduleState {
  const KidScheduleState({
    this.status = KidScheduleStatus.initial,
    this.saving = false,
    this.startTime,
    this.endTime,
    this.allowedDays = const [],
    this.formNonce = 0,
    this.errorMessage,
    this.notice,
    this.noticeNonce = 0,
  });

  final KidScheduleStatus status;
  final bool saving;
  final String? startTime;
  final String? endTime;
  final List<int> allowedDays;
  final int formNonce;
  final String? errorMessage;
  final String? notice;
  final int noticeNonce;

  KidScheduleState copyWith({
    KidScheduleStatus? status,
    bool? saving,
    String? startTime,
    String? endTime,
    List<int>? allowedDays,
    int? formNonce,
    String? errorMessage,
    String? notice,
    int? noticeNonce,
    bool clearStart = false,
    bool clearEnd = false,
    bool clearError = false,
    bool clearNotice = false,
  }) {
    return KidScheduleState(
      status: status ?? this.status,
      saving: saving ?? this.saving,
      startTime: clearStart ? null : startTime ?? this.startTime,
      endTime: clearEnd ? null : endTime ?? this.endTime,
      allowedDays: allowedDays ?? this.allowedDays,
      formNonce: formNonce ?? this.formNonce,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeNonce: noticeNonce ?? this.noticeNonce,
    );
  }
}

class KidScheduleBloc extends Bloc<KidScheduleEvent, KidScheduleState> {
  KidScheduleBloc(this._repository, this.kidId)
    : super(const KidScheduleState()) {
    on<KidScheduleStarted>(_onStarted);
    on<KidScheduleSaveRequested>(_onSave, transformer: droppable());
  }

  final FamilyPaymentsRepository _repository;
  final String kidId;

  Future<void> _onStarted(
    KidScheduleStarted event,
    Emitter<KidScheduleState> emit,
  ) async {
    emit(
      state.copyWith(
        status: KidScheduleStatus.loading,
        clearError: true,
        clearNotice: true,
      ),
    );
    final result = await _repository.kidSchedule(kidId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            status: KidScheduleStatus.ready,
            saving: false,
            startTime: value.startTime,
            endTime: value.endTime,
            clearStart: value.startTime == null,
            clearEnd: value.endTime == null,
            allowedDays: List<int>.from(value.allowedDays),
            formNonce: state.formNonce + 1,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            status: KidScheduleStatus.failure,
            saving: false,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
    }
  }

  Future<void> _onSave(
    KidScheduleSaveRequested event,
    Emitter<KidScheduleState> emit,
  ) async {
    emit(state.copyWith(saving: true, clearNotice: true));
    final days = List<int>.from(event.allowedDays)..sort();
    final result = await _repository.saveKidSchedule(
      kidId: kidId,
      schedule: KidScheduleRules(
        startTime: event.startTime,
        endTime: event.endTime,
        allowedDays: days,
      ),
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success():
        emit(
          state.copyWith(
            saving: false,
            notice: 'Horarios guardados.',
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
