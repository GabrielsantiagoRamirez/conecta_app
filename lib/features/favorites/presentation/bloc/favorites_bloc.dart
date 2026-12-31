import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../discovery/data/repositories/business_categories_repository.dart';
import '../../../discovery/domain/entities/business_category.dart';
import '../../domain/entities/favorite_business.dart';
import '../../domain/entities/favorite_filters.dart';
import '../../domain/repositories/favorites_repository.dart';

sealed class FavoritesEvent {
  const FavoritesEvent();
}

final class FavoritesStarted extends FavoritesEvent {
  const FavoritesStarted();
}

final class FavoritesRefresh extends FavoritesEvent {
  const FavoritesRefresh();
}

final class FavoritesItemRemoved extends FavoritesEvent {
  const FavoritesItemRemoved(this.businessId);

  final String businessId;
}

final class FavoritesLoadMore extends FavoritesEvent {
  const FavoritesLoadMore();
}

final class FavoritesApplyFilters extends FavoritesEvent {
  const FavoritesApplyFilters(this.filters);

  final FavoriteFilters filters;
}

final class FavoritesPreviewLoad extends FavoritesEvent {
  const FavoritesPreviewLoad({this.country, this.city});

  final String? country;
  final String? city;
}

enum FavoritesStatus { initial, loading, loaded, failure }

class FavoritesState {
  const FavoritesState({
    this.status = FavoritesStatus.initial,
    this.items = const [],
    this.categories = const [],
    this.filters = const FavoriteFilters(),
    this.page = 1,
    this.hasMore = true,
    this.loadingMore = false,
    this.errorMessage,
    this.loadSerial = 0,
    this.preview = false,
  });

  final FavoritesStatus status;
  final List<FavoriteBusiness> items;
  final List<BusinessCategory> categories;
  final FavoriteFilters filters;
  final int page;
  final bool hasMore;
  final bool loadingMore;
  final String? errorMessage;
  final int loadSerial;
  final bool preview;

  bool get isLoading => status == FavoritesStatus.loading;

  FavoritesState copyWith({
    FavoritesStatus? status,
    List<FavoriteBusiness>? items,
    List<BusinessCategory>? categories,
    FavoriteFilters? filters,
    int? page,
    bool? hasMore,
    bool? loadingMore,
    String? errorMessage,
    int? loadSerial,
    bool? preview,
    bool clearError = false,
  }) {
    return FavoritesState(
      status: status ?? this.status,
      items: items ?? this.items,
      categories: categories ?? this.categories,
      filters: filters ?? this.filters,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      loadSerial: loadSerial ?? this.loadSerial,
      preview: preview ?? this.preview,
    );
  }
}

class FavoritesBloc extends Bloc<FavoritesEvent, FavoritesState> {
  FavoritesBloc(this._favorites, this._categories, this._location)
    : super(const FavoritesState()) {
    on<FavoritesStarted>(_onStarted);
    on<FavoritesItemRemoved>((event, emit) {
      ++_generation;
      emit(state.copyWith(
        items: state.items.where((item) => item.businessId != event.businessId).toList(),
        loadingMore: false,
      ));
    });
    on<FavoritesRefresh>(_onRefresh, transformer: restartable());
    on<FavoritesApplyFilters>(_onApplyFilters, transformer: restartable());
    on<FavoritesLoadMore>(_onLoadMore, transformer: droppable());
    on<FavoritesPreviewLoad>(_onPreview, transformer: restartable());
  }

  final FavoritesRepository _favorites;
  final BusinessCategoriesRepository _categories;
  final LocationService _location;
  int _generation = 0;

  Future<void> _onStarted(
    FavoritesStarted event,
    Emitter<FavoritesState> emit,
  ) async {
    final categoriesResult = await _categories.all();
    if (isClosed || emit.isDone) return;
    final categories = categoriesResult.when(
      success: (items) => items,
      failure: (_) => state.categories,
    );
    emit(state.copyWith(categories: categories));
    await _fetch(emit, reset: true, generation: ++_generation);
  }

  Future<void> _onRefresh(
    FavoritesRefresh event,
    Emitter<FavoritesState> emit,
  ) => _fetch(emit, reset: true, generation: ++_generation);

  Future<void> _onApplyFilters(
    FavoritesApplyFilters event,
    Emitter<FavoritesState> emit,
  ) async {
    emit(state.copyWith(filters: event.filters));
    await _fetch(emit, reset: true, generation: ++_generation);
  }

  Future<void> _onLoadMore(
    FavoritesLoadMore event,
    Emitter<FavoritesState> emit,
  ) async {
    if (!state.hasMore || state.isLoading || state.loadingMore) return;
    await _fetch(emit, reset: false, generation: _generation);
  }

  Future<void> _onPreview(
    FavoritesPreviewLoad event,
    Emitter<FavoritesState> emit,
  ) async {
    final generation = ++_generation;
    emit(
      state.copyWith(
        preview: true,
        filters: FavoriteFilters(
          country: event.country,
          city: event.city,
          sortBy: FavoriteSortBy.recent,
          pageSize: 6,
        ),
      ),
    );
    final result = await _favorites.list(state.filters);
    if (isClosed || emit.isDone || generation != _generation) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: FavoritesStatus.loaded,
          items: items,
          preview: true,
          loadSerial: state.loadSerial + 1,
          clearError: true,
        ),
      ),
      failure: (_) => emit(
        state.copyWith(
          status: FavoritesStatus.loaded,
          items: const [],
          preview: true,
          loadSerial: state.loadSerial + 1,
        ),
      ),
    );
  }

  Future<void> _fetch(
    Emitter<FavoritesState> emit, {
    required bool reset,
    required int generation,
  }) async {
    if (reset) {
      emit(
        state.copyWith(
          status: FavoritesStatus.loading,
          page: 1,
          hasMore: true,
          loadingMore: false,
          clearError: true,
        ),
      );
    } else {
      emit(state.copyWith(loadingMore: true));
    }

    final filters = state.filters;
    final wantsGeo =
        filters.radiusKm != null || filters.sortBy == FavoriteSortBy.distance;
    var lat = filters.nearLat;
    var lng = filters.nearLng;
    if (wantsGeo && (lat == null || lng == null)) {
      try {
        final location = await _location.currentLocation();
        lat = location.latitude;
        lng = location.longitude;
      } catch (_) {}
    }
    if (isClosed || emit.isDone || generation != _generation) return;

    final page = reset ? 1 : state.page;
    final request = FavoriteFilters(
      country: filters.country,
      city: filters.city,
      zone: filters.zone,
      categoryId: filters.categoryId,
      nearLat: wantsGeo ? lat : null,
      nearLng: wantsGeo ? lng : null,
      radiusKm: filters.radiusKm,
      sortBy: filters.sortBy,
      page: page,
      pageSize: filters.pageSize,
    );
    final result = await _favorites.list(request);
    if (isClosed || emit.isDone || generation != _generation) return;
    result.when(
      success: (items) {
        final existing = reset
            ? <String>{}
            : state.items.map((item) => item.businessId).toSet();
        final incoming = items
            .where((item) => existing.add(item.businessId))
            .toList();
        emit(
          state.copyWith(
            status: FavoritesStatus.loaded,
            items: reset ? incoming : [...state.items, ...incoming],
            hasMore: items.length >= request.pageSize,
            page: page + 1,
            loadingMore: false,
            loadSerial: state.loadSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: FavoritesStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          loadingMore: false,
          loadSerial: state.loadSerial + 1,
        ),
      ),
    );
  }
}
