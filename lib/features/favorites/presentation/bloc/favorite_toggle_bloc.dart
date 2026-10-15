import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/sync/home_feed_refresh.dart';
import '../../domain/entities/favorite_filters.dart';
import '../../domain/repositories/favorites_repository.dart';

sealed class FavoriteToggleEvent {
  const FavoriteToggleEvent();
}

final class FavoriteToggleSync extends FavoriteToggleEvent {
  const FavoriteToggleSync({
    required this.businessId,
    required this.initialValue,
  });

  final String businessId;
  final bool initialValue;
}

final class FavoriteTogglePressed extends FavoriteToggleEvent {
  const FavoriteTogglePressed({
    required this.businessId,
    this.checkLimit = false,
    this.canAdd,
  });

  final String businessId;
  final bool checkLimit;
  final bool Function(int currentCount)? canAdd;
}

final class FavoriteToggleClearUpgrade extends FavoriteToggleEvent {
  const FavoriteToggleClearUpgrade();
}

class FavoriteToggleState {
  const FavoriteToggleState({
    this.favorite = false,
    this.busy = false,
    this.needsUpgrade = false,
    this.actionError,
    this.notice,
    this.reportFavorite = false,
    this.signal = 0,
  });

  final bool favorite;
  final bool busy;
  final bool needsUpgrade;
  final Object? actionError;
  final String? notice;
  final bool reportFavorite;
  final int signal;

  FavoriteToggleState copyWith({
    bool? favorite,
    bool? busy,
    bool? needsUpgrade,
    Object? actionError,
    String? notice,
    bool? reportFavorite,
    int? signal,
    bool clearError = false,
    bool clearNotice = false,
  }) {
    return FavoriteToggleState(
      favorite: favorite ?? this.favorite,
      busy: busy ?? this.busy,
      needsUpgrade: needsUpgrade ?? this.needsUpgrade,
      actionError: clearError ? null : actionError ?? this.actionError,
      notice: clearNotice ? null : notice ?? this.notice,
      reportFavorite: reportFavorite ?? this.reportFavorite,
      signal: signal ?? this.signal,
    );
  }
}

class FavoriteToggleBloc
    extends Bloc<FavoriteToggleEvent, FavoriteToggleState> {
  FavoriteToggleBloc(this._repository) : super(const FavoriteToggleState()) {
    on<FavoriteToggleSync>(_onSync, transformer: restartable());
    on<FavoriteTogglePressed>(_onPressed, transformer: droppable());
    on<FavoriteToggleClearUpgrade>(
      (event, emit) => emit(state.copyWith(needsUpgrade: false)),
    );
  }

  final FavoritesRepository _repository;

  Future<void> _onSync(
    FavoriteToggleSync event,
    Emitter<FavoriteToggleState> emit,
  ) async {
    emit(
      state.copyWith(
        favorite: event.initialValue,
        busy: false,
        reportFavorite: false,
      ),
    );
    if (event.businessId.isEmpty) return;
    final result = await _repository.check(event.businessId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) {
        if (state.favorite == value) return;
        emit(
          state.copyWith(
            favorite: value,
            reportFavorite: true,
            clearNotice: true,
            clearError: true,
            signal: state.signal + 1,
          ),
        );
      },
      failure: (_) {},
    );
  }

  Future<void> _onPressed(
    FavoriteTogglePressed event,
    Emitter<FavoriteToggleState> emit,
  ) async {
    if (state.busy || event.businessId.isEmpty) return;
    if (!state.favorite && event.checkLimit) {
      final listResult = await _repository.list(
        const FavoriteFilters(pageSize: 200),
      );
      if (isClosed || emit.isDone) return;
      final currentCount = listResult.when(
        success: (items) => items.length,
        failure: (_) => 0,
      );
      final canAdd = event.canAdd;
      if (canAdd != null && !canAdd(currentCount)) {
        emit(
          state.copyWith(
            needsUpgrade: true,
            reportFavorite: false,
            clearError: true,
            signal: state.signal + 1,
          ),
        );
        return;
      }
    }

    emit(state.copyWith(busy: true, clearError: true, clearNotice: true));
    final removing = state.favorite;
    final result = removing
        ? await _repository.remove(event.businessId)
        : await _repository.add(event.businessId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) {
        final favorite = !removing;
        HomeFeedRefresh.instance.favoritesChanged();
        emit(
          state.copyWith(
            busy: false,
            favorite: favorite,
            needsUpgrade: false,
            reportFavorite: true,
            notice: favorite
                ? 'Establecimiento agregado a favoritos.'
                : 'Establecimiento quitado de favoritos.',
            clearError: true,
            signal: state.signal + 1,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          reportFavorite: false,
          actionError: error,
          clearNotice: true,
          signal: state.signal + 1,
        ),
      ),
    );
  }
}
