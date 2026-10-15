import '../../domain/entities/global_search_models.dart';

enum GlobalSearchStatus { initial, loading, loaded, empty, failure }

class GlobalSearchState {
  const GlobalSearchState({
    this.status = GlobalSearchStatus.initial,
    this.query = '',
    this.selectedType,
    this.items = const [],
    this.counts = const GlobalSearchCounts(),
    this.total = 0,
    this.errorMessage,
    this.usingLocation = false,
  });

  final GlobalSearchStatus status;
  final String query;

  /// null = todos los tipos.
  final GlobalSearchItemType? selectedType;
  final List<GlobalSearchItem> items;
  final GlobalSearchCounts counts;
  final int total;
  final String? errorMessage;
  final bool usingLocation;

  GlobalSearchState copyWith({
    GlobalSearchStatus? status,
    String? query,
    GlobalSearchItemType? selectedType,
    bool clearSelectedType = false,
    List<GlobalSearchItem>? items,
    GlobalSearchCounts? counts,
    int? total,
    String? errorMessage,
    bool clearError = false,
    bool? usingLocation,
  }) {
    return GlobalSearchState(
      status: status ?? this.status,
      query: query ?? this.query,
      selectedType: clearSelectedType
          ? null
          : (selectedType ?? this.selectedType),
      items: items ?? this.items,
      counts: counts ?? this.counts,
      total: total ?? this.total,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      usingLocation: usingLocation ?? this.usingLocation,
    );
  }
}
