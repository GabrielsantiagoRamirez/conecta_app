import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../storage/secure_storage.dart';
import 'experience_mode.dart';
import 'experience_mode_event.dart';

export 'experience_mode_event.dart';

class ExperienceModeState {
  const ExperienceModeState({required this.mode, required this.hasSelection});

  ExperienceModeState.unselected()
    : mode = ExperienceModeX.fromLocalTime(),
      hasSelection = false;

  final ExperienceMode mode;
  final bool hasSelection;
}

class ExperienceModeBloc
    extends Bloc<ExperienceModeEvent, ExperienceModeState> {
  ExperienceModeBloc(this._storage) : super(ExperienceModeState.unselected()) {
    on<ExperienceModeRestore>(_onRestore);
    on<ExperienceModeRequireSelection>(_onRequireSelection);
    on<ExperienceModeApplyLocalTimeSuggestion>(
      _onApplyLocalTimeSuggestion,
      transformer: droppable(),
    );
    on<ExperienceModeToggleMode>(_onToggleMode, transformer: droppable());
    on<ExperienceModeSetMode>(_onSetMode, transformer: droppable());
    on<ExperienceModePreviewMode>(_onPreviewMode);
  }

  static const _storageKey = 'ciervo.experienceMode';

  final SecureStorage _storage;

  /// Espera el siguiente estado. Úsalo cuando la pantalla necesita
  /// que el modo quede persistido antes de seguir.
  Future<void> run(ExperienceModeEvent event) async {
    final pending = stream.first;
    add(event);
    await pending;
  }

  Future<void> _onRestore(
    ExperienceModeRestore event,
    Emitter<ExperienceModeState> emit,
  ) async {
    final stored = await _storage.read(_storageKey);
    if (isClosed || emit.isDone) return;
    final mode =
        ExperienceModeX.fromValue(stored) ?? ExperienceModeX.fromLocalTime();
    // Preferencia recordada o sugerencia por hora local; no elige la sesión.
    emit(ExperienceModeState(mode: mode, hasSelection: false));
  }

  void _onRequireSelection(
    ExperienceModeRequireSelection event,
    Emitter<ExperienceModeState> emit,
  ) {
    emit(ExperienceModeState(mode: state.mode, hasSelection: false));
  }

  /// Aplica el modo sugerido por la hora local del dispositivo.
  Future<void> _onApplyLocalTimeSuggestion(
    ExperienceModeApplyLocalTimeSuggestion event,
    Emitter<ExperienceModeState> emit,
  ) {
    return _setMode(ExperienceModeX.fromLocalTime(), emit);
  }

  Future<void> _onToggleMode(
    ExperienceModeToggleMode event,
    Emitter<ExperienceModeState> emit,
  ) {
    final next = switch (state.mode) {
      ExperienceMode.day => ExperienceMode.night,
      ExperienceMode.night => ExperienceMode.allDay,
      ExperienceMode.allDay => ExperienceMode.day,
    };
    return _setMode(next, emit);
  }

  Future<void> _onSetMode(
    ExperienceModeSetMode event,
    Emitter<ExperienceModeState> emit,
  ) {
    return _setMode(event.mode, emit);
  }

  Future<void> _setMode(
    ExperienceMode mode,
    Emitter<ExperienceModeState> emit,
  ) async {
    await _storage.write(_storageKey, mode.apiValue);
    if (isClosed || emit.isDone) return;
    emit(ExperienceModeState(mode: mode, hasSelection: true));
  }

  /// Actualiza el look (tema/badge) sin confirmar la sesión ni persistir.
  void _onPreviewMode(
    ExperienceModePreviewMode event,
    Emitter<ExperienceModeState> emit,
  ) {
    if (state.mode == event.mode && !state.hasSelection) return;
    emit(ExperienceModeState(mode: event.mode, hasSelection: false));
  }
}
