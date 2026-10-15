import '../../domain/entities/marketplace_models.dart';

sealed class MarketplaceEvent {
  const MarketplaceEvent();
}

final class MarketplaceInitialize extends MarketplaceEvent {
  const MarketplaceInitialize();
}

final class MarketplaceRefreshFeed extends MarketplaceEvent {
  const MarketplaceRefreshFeed({this.reset = false});

  final bool reset;
}

final class MarketplaceLoadMore extends MarketplaceEvent {
  const MarketplaceLoadMore();
}

final class MarketplaceApplyQuery extends MarketplaceEvent {
  const MarketplaceApplyQuery(this.query);

  final MarketplaceFeedQuery query;
}

final class MarketplaceSearch extends MarketplaceEvent {
  const MarketplaceSearch(this.text);

  final String text;
}

final class MarketplaceClearFilters extends MarketplaceEvent {
  const MarketplaceClearFilters();
}

final class MarketplaceToggleFavorite extends MarketplaceEvent {
  const MarketplaceToggleFavorite(this.promo);

  final MarketplacePromo promo;
}
