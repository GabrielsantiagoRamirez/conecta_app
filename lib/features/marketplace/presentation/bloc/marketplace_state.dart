import '../../domain/entities/marketplace_models.dart';

enum MarketplaceStatus { initial, loading, loaded, empty, failure }

class MarketplaceState {
  const MarketplaceState({
    this.status = MarketplaceStatus.initial,
    this.items = const [],
    this.highlights = const [],
    this.popular = const [],
    this.cashback = const [],
    this.points = const [],
    this.nearby = const [],
    this.filtersCatalog = const MarketplaceFiltersCatalog(),
    this.query = const MarketplaceFeedQuery(),
    this.errorMessage,
    this.hasMore = false,
    this.loadingMore = false,
  });

  final MarketplaceStatus status;
  final List<MarketplacePromo> items;
  final List<MarketplacePromo> highlights;
  final List<MarketplacePromo> popular;
  final List<MarketplacePromo> cashback;
  final List<MarketplacePromo> points;
  final List<MarketplacePromo> nearby;
  final MarketplaceFiltersCatalog filtersCatalog;
  final MarketplaceFeedQuery query;
  final String? errorMessage;
  final bool hasMore;
  final bool loadingMore;

  MarketplaceState copyWith({
    MarketplaceStatus? status,
    List<MarketplacePromo>? items,
    List<MarketplacePromo>? highlights,
    List<MarketplacePromo>? popular,
    List<MarketplacePromo>? cashback,
    List<MarketplacePromo>? points,
    List<MarketplacePromo>? nearby,
    MarketplaceFiltersCatalog? filtersCatalog,
    MarketplaceFeedQuery? query,
    String? errorMessage,
    bool clearError = false,
    bool? hasMore,
    bool? loadingMore,
  }) => MarketplaceState(
    status: status ?? this.status,
    items: items ?? this.items,
    highlights: highlights ?? this.highlights,
    popular: popular ?? this.popular,
    cashback: cashback ?? this.cashback,
    points: points ?? this.points,
    nearby: nearby ?? this.nearby,
    filtersCatalog: filtersCatalog ?? this.filtersCatalog,
    query: query ?? this.query,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}
