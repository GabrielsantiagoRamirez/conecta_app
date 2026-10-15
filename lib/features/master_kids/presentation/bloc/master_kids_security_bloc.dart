import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';

sealed class MasterKidsSecurityEvent {
  const MasterKidsSecurityEvent();
}

final class MasterKidsSecurityStarted extends MasterKidsSecurityEvent {
  const MasterKidsSecurityStarted({this.page});

  final int? page;
}

final class MasterKidsSecurityErrorDismissed extends MasterKidsSecurityEvent {
  const MasterKidsSecurityErrorDismissed();
}

final class MasterKidsSecurityExportFinished extends MasterKidsSecurityEvent {
  const MasterKidsSecurityExportFinished();
}

enum MasterKidsSecurityAction { block, unblock, reset, export }

final class MasterKidsSecurityActionRequested extends MasterKidsSecurityEvent {
  const MasterKidsSecurityActionRequested(this.action, {this.reason});

  final MasterKidsSecurityAction action;
  final String? reason;
}

class MasterKidsSecurityState {
  const MasterKidsSecurityState({
    this.busy = true,
    this.dashboard,
    this.attempts,
    this.audit,
    this.status,
    this.error,
    this.auditPage = 1,
    this.export,
    this.exportNonce = 0,
  });

  final bool busy;
  final MasterDashboard? dashboard;
  final List<SecurityAttempt>? attempts;
  final KidAuditPage? audit;
  final KidsShieldSecurityStatus? status;
  final String? error;
  final int auditPage;
  final AuditExport? export;
  final int exportNonce;

  MasterKidsSecurityState copyWith({
    bool? busy,
    MasterDashboard? dashboard,
    List<SecurityAttempt>? attempts,
    KidAuditPage? audit,
    KidsShieldSecurityStatus? status,
    String? error,
    bool clearError = false,
    int? auditPage,
    AuditExport? export,
    int? exportNonce,
  }) {
    return MasterKidsSecurityState(
      busy: busy ?? this.busy,
      dashboard: dashboard ?? this.dashboard,
      attempts: attempts ?? this.attempts,
      audit: audit ?? this.audit,
      status: status ?? this.status,
      error: clearError ? null : error ?? this.error,
      auditPage: auditPage ?? this.auditPage,
      export: export ?? this.export,
      exportNonce: exportNonce ?? this.exportNonce,
    );
  }
}

class MasterKidsSecurityBloc
    extends Bloc<MasterKidsSecurityEvent, MasterKidsSecurityState> {
  MasterKidsSecurityBloc(this._repository, this.kidId)
    : super(const MasterKidsSecurityState()) {
    on<MasterKidsSecurityStarted>(_onStarted, transformer: restartable());
    on<MasterKidsSecurityActionRequested>(_onAction, transformer: droppable());
    on<MasterKidsSecurityExportFinished>(_onExportFinished);
    on<MasterKidsSecurityErrorDismissed>(_onDismissed);
  }

  final MasterKidsRepository _repository;
  final int kidId;
  static const pageSize = 25;

  Future<void> _onStarted(
    MasterKidsSecurityStarted event,
    Emitter<MasterKidsSecurityState> emit,
  ) async {
    final page = event.page ?? state.auditPage;
    if (event.page != null && (page < 1 || page == state.auditPage)) return;
    await _load(emit, page);
  }

  void _onExportFinished(
    MasterKidsSecurityExportFinished event,
    Emitter<MasterKidsSecurityState> emit,
  ) {
    emit(state.copyWith(busy: false));
  }

  void _onDismissed(
    MasterKidsSecurityErrorDismissed event,
    Emitter<MasterKidsSecurityState> emit,
  ) {
    emit(state.copyWith(clearError: true));
  }

  Future<void> _onAction(
    MasterKidsSecurityActionRequested event,
    Emitter<MasterKidsSecurityState> emit,
  ) async {
    emit(state.copyWith(busy: true));
    if (event.action == MasterKidsSecurityAction.export) {
      final result = await _repository.exportAudit(kidId: kidId);
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            state.copyWith(export: value, exportNonce: state.exportNonce + 1),
          );
        case Failure(:final error):
          emit(state.copyWith(busy: false, error: error.toString()));
      }
      return;
    }
    final failure = await _mutate(event);
    if (isClosed || emit.isDone) return;
    if (failure != null) {
      emit(state.copyWith(busy: false, error: failure));
      return;
    }
    await _load(emit, state.auditPage);
  }

  Future<void> _load(Emitter<MasterKidsSecurityState> emit, int page) async {
    emit(state.copyWith(busy: true, clearError: true, auditPage: page));
    final dashboardResult = await _repository.dashboard();
    if (isClosed || emit.isDone) return;
    final attemptsResult = await _repository.attempts(kidId);
    if (isClosed || emit.isDone) return;
    final auditResult = await _repository.audit(
      kidId: kidId,
      page: page,
      pageSize: pageSize,
    );
    if (isClosed || emit.isDone) return;
    final statusResult = await _repository.securityStatus(kidId);
    if (isClosed || emit.isDone) return;

    var dashboard = state.dashboard;
    var attempts = state.attempts;
    var audit = state.audit;
    var status = state.status;
    String? message;
    switch (dashboardResult) {
      case Success(:final value):
        dashboard = value;
      case Failure(:final error):
        message = error.toString();
    }
    switch (attemptsResult) {
      case Success(:final value):
        attempts = value;
      case Failure(:final error):
        message ??= error.toString();
    }
    switch (auditResult) {
      case Success(:final value):
        audit = value;
      case Failure(:final error):
        message ??= error.toString();
    }
    switch (statusResult) {
      case Success(:final value):
        status = value;
      case Failure():
        break;
    }
    emit(
      state.copyWith(
        busy: false,
        dashboard: dashboard,
        attempts: attempts,
        audit: audit,
        status: status,
        error: message,
        clearError: message == null,
        auditPage: page,
      ),
    );
  }

  Future<String?> _mutate(MasterKidsSecurityActionRequested event) async {
    final command = KidsSecurityActionCommand(
      kidId: kidId,
      reason: event.reason,
    );
    switch (event.action) {
      case MasterKidsSecurityAction.block:
        return _failure(await _repository.blockAll(command));
      case MasterKidsSecurityAction.unblock:
        return _failure(await _repository.unblockAll(command));
      case MasterKidsSecurityAction.reset:
        return _failure(await _repository.resetAttempts(kidId));
      case MasterKidsSecurityAction.export:
        return null;
    }
  }

  String? _failure<T>(Result<T> result) => switch (result) {
    Success() => null,
    Failure(:final error) => error.toString(),
  };
}
