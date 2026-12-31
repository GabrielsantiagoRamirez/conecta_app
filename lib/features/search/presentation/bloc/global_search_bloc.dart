import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../domain/entities/global_search_models.dart';
import '../../domain/repositories/global_search_repository.dart';
import 'global_search_event.dart';
import 'global_search_state.dart';

class GlobalSearchBloc extends Bloc<GlobalSearchEvent, GlobalSearchState> {
  GlobalSearchBloc({
    required GlobalSearchRepository repository,
    required LocationService locationService,
    String? initialQuery,
  }) : _repository = repository,
       _locationService = locationService,
       super(GlobalSearchState(query: initialQuery?.trim() ?? '')) {
    on<GlobalSearchSearch>(_onSearch, transformer: restartable());
    on<GlobalSearchSelectType>(_onSelectType, transformer: restartable());
    on<GlobalSearchSearchNearby>(_onSearchNearby, transformer: restartable());
  }

  final GlobalSearchRepository _repository;
  final LocationService _locationService;

  bool _open(Emitter<GlobalSearchState> emit) => !isClosed && !emit.isDone;

  Future<void> _onSearch(
    GlobalSearchSearch event,
    Emitter<GlobalSearchState> emit,
  ) => _search(emit, event.query, type: event.type);

  Future<void> _onSelectType(
    GlobalSearchSelectType event,
    Emitter<GlobalSearchState> emit,
  ) async {
    emit(
      state.copyWith(
        selectedType: event.type,
        clearSelectedType: event.type == null,
      ),
    );
    final q = state.query.trim();
    if (q.length >= 2 || state.usingLocation) {
      await _search(emit, q, type: event.type);
    }
  }

  Future<void> _onSearchNearby(
    GlobalSearchSearchNearby event,
    Emitter<GlobalSearchState> emit,
  ) => _searchNearby(emit);

  Future<void> _search(
    Emitter<GlobalSearchState> emit,
    String query, {
    GlobalSearchItemType? type,
  }) async {
    final selected = type ?? state.selectedType;
    emit(
      state.copyWith(
        status: GlobalSearchStatus.loading,
        query: query,
        selectedType: selected,
        clearSelectedType: selected == null,
        clearError: true,
      ),
    );

    final location = query.trim().length < 2 ? await _currentLocation() : null;
    if (!_open(emit)) return;
    final result = await _repository.search(
      query: query,
      latitude: location?.latitude,
      longitude: location?.longitude,
      radiusKm: location == null ? null : 15,
      limit: 30,
      types: selected?.apiTypesParam,
    );
    if (!_open(emit)) return;

    result.when(
      success: (data) {
        final items = data.items;
        emit(
          state.copyWith(
            status: items.isEmpty
                ? GlobalSearchStatus.empty
                : GlobalSearchStatus.loaded,
            items: items,
            counts: data.counts,
            total: data.total,
            usingLocation: location != null,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: GlobalSearchStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          items: const [],
        ),
      ),
    );
  }

  Future<void> _searchNearby(Emitter<GlobalSearchState> emit) async {
    emit(state.copyWith(status: GlobalSearchStatus.loading, clearError: true));
    final location = await _currentLocation();
    if (!_open(emit)) return;
    if (location == null) {
      emit(
        state.copyWith(
          status: GlobalSearchStatus.failure,
          errorMessage:
              'Activa la ubicación para buscar lo que hay cerca de ti.',
        ),
      );
      return;
    }

    final selected = state.selectedType;
    final result = await _repository.search(
      query: '',
      latitude: location.latitude,
      longitude: location.longitude,
      radiusKm: 5,
      limit: 20,
      types: selected?.apiTypesParam,
    );
    if (!_open(emit)) return;

    result.when(
      success: (data) {
        emit(
          state.copyWith(
            status: data.items.isEmpty
                ? GlobalSearchStatus.empty
                : GlobalSearchStatus.loaded,
            query: '',
            items: data.items,
            counts: data.counts,
            total: data.total,
            usingLocation: true,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: GlobalSearchStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<({double latitude, double longitude})?> _currentLocation() async {
    try {
      final loc = await _locationService.currentLocation();
      return (latitude: loc.latitude, longitude: loc.longitude);
    } catch (_) {
      try {
        final last = await _locationService.lastKnownLocation();
        if (last == null) return null;
        return (latitude: last.latitude, longitude: last.longitude);
      } catch (_) {
        return null;
      }
    }
  }
}
