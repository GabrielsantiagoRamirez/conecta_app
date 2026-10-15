import '../../domain/entities/global_search_models.dart';

sealed class GlobalSearchEvent {
  const GlobalSearchEvent();
}

final class GlobalSearchSearch extends GlobalSearchEvent {
  const GlobalSearchSearch(this.query, {this.type});

  final String query;
  final GlobalSearchItemType? type;
}

final class GlobalSearchSelectType extends GlobalSearchEvent {
  const GlobalSearchSelectType(this.type);

  final GlobalSearchItemType? type;
}

final class GlobalSearchSearchNearby extends GlobalSearchEvent {
  const GlobalSearchSearchNearby();
}
