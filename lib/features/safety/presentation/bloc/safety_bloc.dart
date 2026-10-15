import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../identity/data/identity_trust_repository.dart';
import '../../data/models/safety_models.dart';
import '../../domain/repositories/safety_repository.dart';

sealed class SafetyEvent {
  const SafetyEvent();
}

final class SafetyBlockedStarted extends SafetyEvent {
  const SafetyBlockedStarted();
}

final class SafetyUnblock extends SafetyEvent {
  const SafetyUnblock(this.userId);

  final int userId;
}

final class SafetyReport extends SafetyEvent {
  const SafetyReport({
    required this.targetType,
    this.targetId,
    this.reportedUserId,
    required this.reason,
    this.description,
    this.alsoBlock = false,
  });

  final ReportTargetType targetType;
  final String? targetId;
  final int? reportedUserId;
  final ReportReason reason;
  final String? description;
  final bool alsoBlock;
}

final class SafetyBlockUser extends SafetyEvent {
  const SafetyBlockUser(this.userId);

  final int userId;
}

final class SafetyBlockContent extends SafetyEvent {
  const SafetyBlockContent({
    required this.targetType,
    required this.targetId,
  });

  final ReportTargetType targetType;
  final String targetId;
}

final class SafetyAppeal extends SafetyEvent {
  const SafetyAppeal(this.message);

  final String message;
}

enum SafetyStatus { initial, loading, loaded, submitting, done, failure }

class SafetyState {
  const SafetyState({
    this.status = SafetyStatus.initial,
    this.users = const [],
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
    this.completed = false,
  });

  final SafetyStatus status;
  final List<BlockedUserModel> users;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;
  final bool completed;

  SafetyState copyWith({
    SafetyStatus? status,
    List<BlockedUserModel>? users,
    String? errorMessage,
    String? notice,
    int? noticeSeq,
    bool? completed,
    bool clearError = false,
  }) {
    return SafetyState(
      status: status ?? this.status,
      users: users ?? this.users,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
      completed: completed ?? this.completed,
    );
  }
}

class SafetyBloc extends Bloc<SafetyEvent, SafetyState> {
  SafetyBloc(this._repository, {IdentityTrustRepository? trust})
    : _trust = trust,
      super(const SafetyState()) {
    on<SafetyBlockedStarted>(_onLoad);
    on<SafetyUnblock>(_onUnblock, transformer: droppable());
    on<SafetyReport>(_onReport, transformer: droppable());
    on<SafetyBlockUser>(_onBlockUser, transformer: droppable());
    on<SafetyBlockContent>(_onBlockContent, transformer: droppable());
    on<SafetyAppeal>(_onAppeal, transformer: droppable());
  }

  final SafetyRepository _repository;
  final IdentityTrustRepository? _trust;

  Future<void> _onLoad(
    SafetyBlockedStarted event,
    Emitter<SafetyState> emit,
  ) async {
    emit(state.copyWith(status: SafetyStatus.loading, clearError: true));
    final result = await _repository.blockedUsers();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (users) => emit(
        state.copyWith(status: SafetyStatus.loaded, users: users),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: SafetyStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onUnblock(
    SafetyUnblock event,
    Emitter<SafetyState> emit,
  ) async {
    final result = await _repository.unblockUser(event.userId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          users: state.users.where((user) => user.userId != event.userId).toList(),
          notice: 'Usuario desbloqueado.',
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onReport(SafetyReport event, Emitter<SafetyState> emit) async {
    emit(state.copyWith(status: SafetyStatus.submitting, completed: false));
    final reportResult = await _repository.createReport(
      targetType: event.targetType,
      targetId: event.targetId,
      reportedUserId: event.reportedUserId,
      reason: event.reason,
      description: event.description,
    );
    if (isClosed || emit.isDone) return;
    await reportResult.when(
      success: (_) async {
        if (event.alsoBlock && event.reportedUserId != null) {
          final blockResult = await _repository.blockUser(event.reportedUserId!);
          if (isClosed || emit.isDone) return;
          blockResult.when(
            success: (_) => emit(
              state.copyWith(
                status: SafetyStatus.done,
                completed: true,
                notice: 'Reporte enviado y usuario bloqueado.',
                noticeSeq: state.noticeSeq + 1,
              ),
            ),
            failure: (error) => emit(
              state.copyWith(
                status: SafetyStatus.loaded,
                notice: UserErrorMessage.from(error),
                noticeSeq: state.noticeSeq + 1,
              ),
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            status: SafetyStatus.done,
            completed: true,
            notice: 'Gracias por ayudarnos a mantener segura la comunidad.',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
      failure: (error) async {
        emit(
          state.copyWith(
            status: SafetyStatus.loaded,
            notice: UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
    );
  }

  Future<void> _onBlockUser(
    SafetyBlockUser event,
    Emitter<SafetyState> emit,
  ) async {
    final result = await _repository.blockUser(event.userId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          completed: true,
          notice: 'Usuario bloqueado correctamente.',
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onBlockContent(
    SafetyBlockContent event,
    Emitter<SafetyState> emit,
  ) async {
    final result = await _repository.blockContent(
      targetType: event.targetType,
      targetId: event.targetId,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          completed: true,
          notice: 'Contenido bloqueado correctamente.',
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onAppeal(SafetyAppeal event, Emitter<SafetyState> emit) async {
    final trust = _trust;
    if (trust == null) return;
    final result = await trust.appeal(event.message);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          notice: 'Recibimos tu solicitud de revisión.',
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
