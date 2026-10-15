import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../domain/entities/marketplace_models.dart';
import '../../domain/repositories/marketplace_repository.dart';
import 'marketplace_event.dart';
import 'marketplace_state.dart';

class MarketplaceBloc extends Bloc<MarketplaceEvent, MarketplaceState> {
  MarketplaceBloc({
    required MarketplaceRepository repository,
    required LocationService locationService,
  }) : _repository = repository,
       _locationService = locationService,
       super(const MarketplaceState()) {
    on<MarketplaceInitialize>(_onInitialize);
    on<MarketplaceRefreshFeed>(_onRefreshFeed);
    on<MarketplaceLoadMore>(_onLoadMore, transformer: sequential());
    on<MarketplaceApplyQuery>(_onApplyQuery);
    on<MarketplaceSearch>(_onSearch, transformer: restartable());
    on<MarketplaceClearFilters>(_onClearFilters);
    on<MarketplaceToggleFavorite>(_onToggleFavorite);
  }

  final MarketplaceRepository _repository;
  final LocationService _locationService;

  bool _open(Emitter<MarketplaceState> emit) => !isClosed && !emit.isDone;

  Future<void> _onInitialize(
    MarketplaceInitialize event,
    Emitter<MarketplaceState> emit,
  ) => _initialize(emit);

  Future<void> _onRefreshFeed(
    MarketplaceRefreshFeed event,
    Emitter<MarketplaceState> emit,
  ) => _refreshFeed(emit, reset: event.reset);

  Future<void> _onLoadMore(
    MarketplaceLoadMore event,
    Emitter<MarketplaceState> emit,
  ) => _loadMore(emit);

  Future<void> _onApplyQuery(
    MarketplaceApplyQuery event,
    Emitter<MarketplaceState> emit,
  ) => _applyQuery(emit, event.query);

  Future<void> _onSearch(
    MarketplaceSearch event,
    Emitter<MarketplaceState> emit,
  ) => _search(emit, event.text);

  Future<void> _onClearFilters(
    MarketplaceClearFilters event,
    Emitter<MarketplaceState> emit,
  ) => _clearFilters(emit);

  Future<void> _onToggleFavorite(
    MarketplaceToggleFavorite event,
    Emitter<MarketplaceState> emit,
  ) => _toggleFavorite(emit, event.promo);

  Future<void> _initialize(Emitter<MarketplaceState> emit) async {
    emit(state.copyWith(status: MarketplaceStatus.loading, clearError: true));
    final filtersResult = await _repository.filters();
    if (!_open(emit)) return;
    filtersResult.when(
      success: (catalog) => emit(state.copyWith(filtersCatalog: catalog)),
      failure: (_) {},
    );
    await Future.wait([_loadSections(emit), _refreshFeed(emit, reset: true)]);
  }

  Future<void> _refreshFeed(
    Emitter<MarketplaceState> emit, {
    bool reset = false,
  }) async {
    final query = reset ? state.query.copyWith(page: 1) : state.query;
    if (reset) {
      emit(
        state.copyWith(
          status: MarketplaceStatus.loading,
          query: query,
          clearError: true,
        ),
      );
    }

    final search = query.buscar?.trim();
    if (search != null && search.isNotEmpty) {
      final result = await _repository.search(search, limit: query.limit);
      if (!_open(emit)) return;
      result.when(
        success: (items) => emit(
          state.copyWith(
            status: items.isEmpty
                ? MarketplaceStatus.empty
                : MarketplaceStatus.loaded,
            items: items,
            query: query,
            hasMore: false,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: MarketplaceStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
      return;
    }

    final result = await _repository.feed(query);
    if (!_open(emit)) return;
    result.when(
      success: (page) {
        final items = reset ? page.items : [...state.items, ...page.items];
        emit(
          state.copyWith(
            status: items.isEmpty
                ? MarketplaceStatus.empty
                : MarketplaceStatus.loaded,
            items: items,
            query: query.copyWith(page: page.page),
            hasMore: page.hasMore,
            loadingMore: false,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: MarketplaceStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          loadingMore: false,
        ),
      ),
    );
  }

  Future<void> _loadMore(Emitter<MarketplaceState> emit) async {
    if (!state.hasMore || state.loadingMore) return;
    emit(state.copyWith(loadingMore: true));
    final next = state.query.copyWith(page: state.query.page + 1);
    emit(state.copyWith(query: next));
    await _refreshFeed(emit);
  }

  Future<void> _applyQuery(
    Emitter<MarketplaceState> emit,
    MarketplaceFeedQuery query,
  ) async {
    emit(state.copyWith(query: query.copyWith(page: 1)));
    await _refreshFeed(emit, reset: true);
  }

  Future<void> _search(Emitter<MarketplaceState> emit, String text) async {
    await _applyQuery(emit, state.query.copyWith(buscar: text, page: 1));
  }

  Future<void> _clearFilters(Emitter<MarketplaceState> emit) async {
    await _applyQuery(emit, const MarketplaceFeedQuery());
  }

  Future<void> _toggleFavorite(
    Emitter<MarketplaceState> emit,
    MarketplacePromo promo,
  ) async {
    final result = promo.isFavorite
        ? await _repository.removeFavorite(promo.id)
        : await _repository.addFavorite(promo.id);
    if (!_open(emit)) return;
    result.when(
      success: (_) {
        final updated = promo.copyWith(isFavorite: !promo.isFavorite);
        emit(
          state.copyWith(
            items: _replace(state.items, updated),
            highlights: _replace(state.highlights, updated),
            popular: _replace(state.popular, updated),
            cashback: _replace(state.cashback, updated),
            points: _replace(state.points, updated),
            nearby: _replace(state.nearby, updated),
          ),
        );
      },
      failure: (_) {},
    );
  }

  Future<void> _loadSections(Emitter<MarketplaceState> emit) async {
    final highlights = await _repository.highlights(limit: 12);
    if (!_open(emit)) return;
    final popular = await _repository.popular(limit: 12);
    if (!_open(emit)) return;
    final cashback = await _repository.cashbackPromos(limit: 12);
    if (!_open(emit)) return;
    final points = await _repository.pointsPromos(limit: 12);
    if (!_open(emit)) return;

    var nearby = const <MarketplacePromo>[];
    try {
      final location = await _locationService.currentLocation();
      if (!_open(emit)) return;
      final nearbyResult = await _repository.nearby(
        lat: location.latitude,
        lng: location.longitude,
        radio: 15,
        limit: 12,
      );
      if (!_open(emit)) return;
      nearbyResult.when(success: (items) => nearby = items, failure: (_) {});
    } catch (_) {}

    if (!_open(emit)) return;
    emit(
      state.copyWith(
        highlights: highlights.when(
          success: (v) => v,
          failure: (_) => const [],
        ),
        popular: popular.when(success: (v) => v, failure: (_) => const []),
        cashback: cashback.when(success: (v) => v, failure: (_) => const []),
        points: points.when(success: (v) => v, failure: (_) => const []),
        nearby: nearby,
      ),
    );
  }

  List<MarketplacePromo> _replace(
    List<MarketplacePromo> source,
    MarketplacePromo updated,
  ) => source
      .map((item) => item.id == updated.id ? updated : item)
      .toList(growable: false);
}
