import '../../../../core/experience/experience_mode.dart';
import '../../../discovery/domain/entities/discovery_smart_filters.dart';

sealed class HomeDiscoveryEvent {
  const HomeDiscoveryEvent();
}

final class HomeDiscoveryInitialize extends HomeDiscoveryEvent {
  const HomeDiscoveryInitialize();
}

final class HomeDiscoveryLoadCategories extends HomeDiscoveryEvent {
  const HomeDiscoveryLoadCategories();
}

final class HomeDiscoveryRequestLocation extends HomeDiscoveryEvent {
  const HomeDiscoveryRequestLocation();
}

final class HomeDiscoveryLoadNearby extends HomeDiscoveryEvent {
  const HomeDiscoveryLoadNearby();
}

final class HomeDiscoveryLoadGeneral extends HomeDiscoveryEvent {
  const HomeDiscoveryLoadGeneral();
}

final class HomeDiscoverySelectCategory extends HomeDiscoveryEvent {
  const HomeDiscoverySelectCategory(this.category);

  final String category;
}

final class HomeDiscoverySearch extends HomeDiscoveryEvent {
  const HomeDiscoverySearch(this.query, {this.category});

  final String query;
  final String? category;
}

final class HomeDiscoveryApplyFilters extends HomeDiscoveryEvent {
  const HomeDiscoveryApplyFilters(this.filters);

  final DiscoverySmartFilters filters;
}

final class HomeDiscoveryExpandRadius extends HomeDiscoveryEvent {
  const HomeDiscoveryExpandRadius();
}

final class HomeDiscoveryOpenAppSettings extends HomeDiscoveryEvent {
  const HomeDiscoveryOpenAppSettings();
}

final class HomeDiscoveryOpenLocationSettings extends HomeDiscoveryEvent {
  const HomeDiscoveryOpenLocationSettings();
}

final class HomeDiscoverySetExperienceMode extends HomeDiscoveryEvent {
  const HomeDiscoverySetExperienceMode(this.mode, {this.reload = true});

  final ExperienceMode mode;
  final bool reload;
}

final class HomeDiscoverySetCountry extends HomeDiscoveryEvent {
  const HomeDiscoverySetCountry({
    required this.countryCode,
    required this.city,
  });

  final String countryCode;
  final String city;
}
