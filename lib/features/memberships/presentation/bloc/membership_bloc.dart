import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/memberships_repository.dart';
import '../../domain/membership_state.dart';
import 'membership_event.dart';

export 'membership_event.dart';

class MembershipBloc extends Bloc<MembershipEvent, MembershipState> {
  MembershipBloc(this._repository) : super(const MembershipState()) {
    on<MembershipLoad>(_onLoad);
    on<MembershipLoadFresh>(_onLoadFresh);
    on<MembershipClear>(_onClear);
    on<MembershipRefreshIfLoaded>(_onRefreshIfLoaded);
  }

  final MembershipsRepository _repository;
  DateTime? _lastLoadedAt;
  Future<void>? _inFlight;

  /// Evita martillar /me + benefits + limits en picos de usuarios.
  static const cacheTtl = Duration(minutes: 5);

  Future<void> run(MembershipEvent event) {
    add(event);
    return event.completer.future;
  }

  Future<void> _onLoad(
    MembershipLoad event,
    Emitter<MembershipState> emit,
  ) async {
    try {
      await _loadFresh(force: false, emit: emit);
    } finally {
      _finish(event);
    }
  }

  Future<void> _onLoadFresh(
    MembershipLoadFresh event,
    Emitter<MembershipState> emit,
  ) async {
    try {
      await _loadFresh(force: event.force, emit: emit);
    } finally {
      _finish(event);
    }
  }

  void _onClear(MembershipClear event, Emitter<MembershipState> emit) {
    _lastLoadedAt = null;
    _inFlight = null;
    emit(const MembershipState());
    _finish(event);
  }

  Future<void> _onRefreshIfLoaded(
    MembershipRefreshIfLoaded event,
    Emitter<MembershipState> emit,
  ) async {
    try {
      if (state.isLoaded && !state.isLoading) {
        await _loadFresh(force: true, emit: emit);
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _loadFresh({
    required bool force,
    required Emitter<MembershipState> emit,
  }) async {
    if (!force &&
        state.isLoaded &&
        _lastLoadedAt != null &&
        DateTime.now().difference(_lastLoadedAt!) < cacheTtl) {
      return;
    }
    final existing = _inFlight;
    if (existing != null) {
      await existing;
      return;
    }

    final future = _doLoad(emit);
    _inFlight = future;
    try {
      await future;
    } finally {
      if (identical(_inFlight, future)) _inFlight = null;
    }
  }

  Future<void> _doLoad(Emitter<MembershipState> emit) async {
    emit(state.copyWith(isLoading: true, clearError: true));

    final meResult = await _repository.myMembership();
    if (isClosed || emit.isDone) return;
    final benefitsResult = await _repository.benefits();
    if (isClosed || emit.isDone) return;
    final limitsResult = await _repository.limits();
    if (isClosed || emit.isDone) return;

    var me = state.me;
    var benefits = state.benefits;
    var limits = state.limits;
    String? error;

    meResult.when(
      success: (value) => me = value,
      failure: (e) => error ??= UserErrorMessage.from(e),
    );
    benefitsResult.when(
      success: (value) => benefits = value,
      failure: (e) => error ??= UserErrorMessage.from(e),
    );
    limitsResult.when(
      success: (value) => limits = value,
      failure: (e) => error ??= UserErrorMessage.from(e),
    );

    if (error == null) _lastLoadedAt = DateTime.now();

    if (isClosed || emit.isDone) return;
    emit(
      MembershipState(
        me: me,
        benefits: benefits,
        limits: limits,
        isLoading: false,
        isLoaded: error == null,
        error: error,
      ),
    );
  }

  void _finish(MembershipEvent event) {
    if (!event.completer.isCompleted) event.completer.complete();
  }
}
