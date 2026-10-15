import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/realtime/movie_realtime_cursor_store.dart';
import '../../data/realtime/movie_realtime_service.dart';
import '../../domain/models/movie_models.dart';

class MovieRealtimeState {
  const MovieRealtimeState({
    this.phase = MovieRealtimePhase.stopped,
    this.cursor = 0,
    this.events = const [],
    this.lastError,
  });

  final MovieRealtimePhase phase;
  final int cursor;
  final List<MovieEvent> events;
  final Object? lastError;

  MovieRealtimeState copyWith({
    MovieRealtimePhase? phase,
    int? cursor,
    List<MovieEvent>? events,
    Object? lastError,
    bool clearError = false,
  }) => MovieRealtimeState(
    phase: phase ?? this.phase,
    cursor: cursor ?? this.cursor,
    events: events ?? this.events,
    lastError: clearError ? null : lastError ?? this.lastError,
  );
}

sealed class MovieRealtimeEvent {
  const MovieRealtimeEvent();
}

final class MovieRealtimeStartSession extends MovieRealtimeEvent {
  const MovieRealtimeStartSession({this.cursor, this.clearEvents = false});

  final int? cursor;
  final bool clearEvents;
}

final class MovieRealtimeStart extends MovieRealtimeEvent {
  const MovieRealtimeStart({this.cursor});

  final int? cursor;
}

final class MovieRealtimePauseSession extends MovieRealtimeEvent {
  const MovieRealtimePauseSession();
}

final class MovieRealtimeStop extends MovieRealtimeEvent {
  const MovieRealtimeStop();
}

final class MovieRealtimeNotified extends MovieRealtimeEvent {
  const MovieRealtimeNotified(this.update);

  final MovieRealtimeUpdate update;
}

class MovieRealtimeBloc extends Bloc<MovieRealtimeEvent, MovieRealtimeState> {
  MovieRealtimeBloc(this._service, {MovieRealtimeCursorStore? cursorStore})
    : _cursorStore = cursorStore,
      super(const MovieRealtimeState()) {
    on<MovieRealtimeStartSession>(_onStartSession);
    on<MovieRealtimeStart>(_onStart);
    on<MovieRealtimePauseSession>(_onPauseSession);
    on<MovieRealtimeStop>(_onStop);
    on<MovieRealtimeNotified>(_onNotified);
  }

  final MovieRealtimeService _service;
  final MovieRealtimeCursorStore? _cursorStore;
  StreamSubscription<MovieRealtimeUpdate>? _subscription;

  bool _open(Emitter<MovieRealtimeState> emit) => !isClosed && !emit.isDone;

  /// Inicia o reanuda una sesión usando el cursor durable conservado por UI.
  Future<void> _onStartSession(
    MovieRealtimeStartSession event,
    Emitter<MovieRealtimeState> emit,
  ) => _startSession(
    emit,
    cursor: event.cursor,
    clearEvents: event.clearEvents,
  );

  /// Alias compatible con integraciones existentes.
  Future<void> _onStart(
    MovieRealtimeStart event,
    Emitter<MovieRealtimeState> emit,
  ) => _startSession(emit, cursor: event.cursor);

  Future<void> _startSession(
    Emitter<MovieRealtimeState> emit, {
    int? cursor,
    bool clearEvents = false,
  }) async {
    await _stop(emit);
    if (!_open(emit)) return;
    final initialCursor = cursor ?? await _cursorStore?.read() ?? 0;
    if (!_open(emit)) return;
    emit(
      state.copyWith(
        cursor: initialCursor,
        events: clearEvents ? const [] : state.events,
        clearError: true,
      ),
    );
    _subscription = _service.watch(cursor: initialCursor).listen(_onUpdate);
  }

  void _onUpdate(MovieRealtimeUpdate update) {
    if (isClosed) return;
    add(MovieRealtimeNotified(update));
  }

  Future<void> _onNotified(
    MovieRealtimeNotified notification,
    Emitter<MovieRealtimeState> emit,
  ) async {
    if (!_open(emit)) return;
    switch (notification.update) {
      case MovieRealtimePhaseChanged(:final phase, :final cursor):
        emit(state.copyWith(phase: phase, cursor: cursor));
        unawaited(_cursorStore?.write(cursor));
      case MovieRealtimeEventReceived(:final event):
        final events = [...state.events, event];
        emit(
          state.copyWith(
            cursor: event.cursor,
            events: events.length > 100
                ? events.sublist(events.length - 100)
                : events,
            clearError: true,
          ),
        );
        unawaited(_cursorStore?.write(event.cursor));
      case MovieRealtimeFailure(:final error, :final cursor):
        emit(state.copyWith(lastError: error, cursor: cursor));
    }
  }

  /// Detiene la conexión. El cursor que debe conservar la sesión queda en el estado.
  Future<void> _onPauseSession(
    MovieRealtimePauseSession event,
    Emitter<MovieRealtimeState> emit,
  ) => _stop(emit);

  Iterable<MovieEvent> eventsForRequest(String requestId) => state.events.where(
    (event) =>
        event.aggregateId == requestId ||
        event.payloadJson?.contains(requestId) == true,
  );

  Future<void> _onStop(
    MovieRealtimeStop event,
    Emitter<MovieRealtimeState> emit,
  ) => _stop(emit);

  Future<void> _stop(Emitter<MovieRealtimeState> emit) async {
    _service.stop();
    await _subscription?.cancel();
    _subscription = null;
    if (!_open(emit)) return;
    emit(state.copyWith(phase: MovieRealtimePhase.stopped));
  }

  @override
  Future<void> close() async {
    _service.stop();
    await _subscription?.cancel();
    return super.close();
  }
}
