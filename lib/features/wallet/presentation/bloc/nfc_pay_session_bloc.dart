import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/nfc_models.dart';
import '../../domain/repositories/wallet_repository.dart';

sealed class NfcPaySessionEvent {
  const NfcPaySessionEvent();
}

final class NfcPaySessionStarted extends NfcPaySessionEvent {
  const NfcPaySessionStarted();
}

final class NfcPaySessionPoll extends NfcPaySessionEvent {
  const NfcPaySessionPoll();
}

final class NfcPaySessionCancel extends NfcPaySessionEvent {
  const NfcPaySessionCancel();
}

enum NfcPaySessionPhase { active, cancelling, paid, closed, cancelled }

class NfcPaySessionState {
  const NfcPaySessionState({
    required this.session,
    this.phase = NfcPaySessionPhase.active,
    this.signal = 0,
  });

  final NfcSession session;
  final NfcPaySessionPhase phase;
  final int signal;

  bool get isCancelling => phase == NfcPaySessionPhase.cancelling;
  bool get isFinished =>
      phase != NfcPaySessionPhase.active &&
      phase != NfcPaySessionPhase.cancelling;

  NfcPaySessionState copyWith({
    NfcSession? session,
    NfcPaySessionPhase? phase,
    int? signal,
  }) {
    return NfcPaySessionState(
      session: session ?? this.session,
      phase: phase ?? this.phase,
      signal: signal ?? this.signal,
    );
  }
}

class NfcPaySessionBloc extends Bloc<NfcPaySessionEvent, NfcPaySessionState> {
  NfcPaySessionBloc(this._repository, {required NfcSession session})
    : super(NfcPaySessionState(session: session)) {
    on<NfcPaySessionStarted>(_onStarted);
    on<NfcPaySessionPoll>(_onPoll, transformer: droppable());
    on<NfcPaySessionCancel>(_onCancel, transformer: droppable());
  }

  final WalletRepository _repository;
  Timer? _pollTimer;

  @override
  Future<void> close() {
    _pollTimer?.cancel();
    return super.close();
  }

  void _onStarted(
    NfcPaySessionStarted event,
    Emitter<NfcPaySessionState> emit,
  ) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!isClosed) add(const NfcPaySessionPoll());
    });
  }

  Future<void> _onPoll(
    NfcPaySessionPoll event,
    Emitter<NfcPaySessionState> emit,
  ) async {
    if (state.isFinished || state.isCancelling) return;
    final result = await _repository.nfcSession(state.session.id);
    if (isClosed || emit.isDone) return;
    if (state.isFinished || state.isCancelling) return;
    result.when(
      success: (session) {
        if (session.isUsed) {
          _stopPolling();
          emit(
            state.copyWith(
              session: session,
              phase: NfcPaySessionPhase.paid,
              signal: state.signal + 1,
            ),
          );
        } else if (session.isCancelled || session.isExpired) {
          _stopPolling();
          emit(
            state.copyWith(
              session: session,
              phase: NfcPaySessionPhase.closed,
              signal: state.signal + 1,
            ),
          );
        } else {
          emit(state.copyWith(session: session));
        }
      },
      failure: (_) {},
    );
  }

  Future<void> _onCancel(
    NfcPaySessionCancel event,
    Emitter<NfcPaySessionState> emit,
  ) async {
    if (state.isFinished) return;
    emit(state.copyWith(phase: NfcPaySessionPhase.cancelling));
    await _repository.cancelNfcSession(state.session.id);
    if (isClosed || emit.isDone) return;
    _stopPolling();
    emit(
      state.copyWith(
        phase: NfcPaySessionPhase.cancelled,
        signal: state.signal + 1,
      ),
    );
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }
}
