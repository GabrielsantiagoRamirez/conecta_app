import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/experience/experience_mode.dart';
import '../../../../core/geo/geo_repository.dart';
import '../../../../core/location/app_location.dart';
import '../../../../core/location/location_failure.dart';
import '../../../../core/location/location_permission_status.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/kids/selected_kid_context.dart';
import '../../../../core/di/service_locator.dart';
import '../../../discovery/domain/entities/business_summary.dart';
import '../../../discovery/domain/entities/discovery_smart_filters.dart';
import '../../../discovery/domain/repositories/discovery_repository.dart';
import '../../../discovery/data/repositories/business_categories_repository.dart';
import '../../../location/data/client_location_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../safety/domain/repositories/safety_repository.dart';
import '../cubit/home_discovery_state.dart';
import 'home_discovery_event.dart';

class HomeDiscoveryBloc extends Bloc<HomeDiscoveryEvent, HomeDiscoveryState> {
  HomeDiscoveryBloc({
    required LocationService locationService,
    required DiscoveryRepository discoveryRepository,
    required ClientLocationRepository clientLocationRepository,
    required BusinessCategoriesRepository businessCategoriesRepository,
    required GeoRepository geoRepository,
    required ProfileRepository profileRepository,
    required ExperienceMode initialExperienceMode,
  }) : _locationService = locationService,
       _discoveryRepository = discoveryRepository,
       _clientLocationRepository = clientLocationRepository,
       _businessCategoriesRepository = businessCategoriesRepository,
       _geoRepository = geoRepository,
       _profileRepository = profileRepository,
       super(HomeDiscoveryState(experienceMode: initialExperienceMode)) {
    on<HomeDiscoveryInitialize>(_onInitialize);
    on<HomeDiscoveryLoadCategories>(_onLoadCategories);
    on<HomeDiscoveryRequestLocation>(_onRequestLocation);
    on<HomeDiscoveryLoadNearby>(_onLoadNearby);
    on<HomeDiscoveryLoadGeneral>(_onLoadGeneral);
    on<HomeDiscoverySelectCategory>(_onSelectCategory);
    on<HomeDiscoverySearch>(_onSearch, transformer: restartable());
    on<HomeDiscoveryApplyFilters>(_onApplyFilters);
    on<HomeDiscoveryExpandRadius>(_onExpandRadius);
    on<HomeDiscoveryOpenAppSettings>(_onOpenAppSettings);
    on<HomeDiscoveryOpenLocationSettings>(_onOpenLocationSettings);
    on<HomeDiscoverySetExperienceMode>(_onSetExperienceMode);
    on<HomeDiscoverySetCountry>(_onSetCountry);
  }

  static const _fallbackCategories = [
    'Top',
    'bar',
    'hoteles',
    'restaurantes',
    'bares',
    'discotecas',
    'licorerias',
    'farmacias',
    'transporte',
  ];

  List<String> get categories =>
      state.categories.isEmpty ? _fallbackCategories : state.categories;

  final LocationService _locationService;
  final DiscoveryRepository _discoveryRepository;
  final ClientLocationRepository _clientLocationRepository;
  final BusinessCategoriesRepository _businessCategoriesRepository;
  final GeoRepository _geoRepository;
  final ProfileRepository _profileRepository;

  bool _open(Emitter<HomeDiscoveryState> emit) => !isClosed && !emit.isDone;

  Future<void> _onInitialize(
    HomeDiscoveryInitialize event,
    Emitter<HomeDiscoveryState> emit,
  ) => _initialize(emit);

  Future<void> _onLoadCategories(
    HomeDiscoveryLoadCategories event,
    Emitter<HomeDiscoveryState> emit,
  ) => _loadCategories(emit);

  Future<void> _onRequestLocation(
    HomeDiscoveryRequestLocation event,
    Emitter<HomeDiscoveryState> emit,
  ) => _requestLocation(emit);

  Future<void> _onLoadNearby(
    HomeDiscoveryLoadNearby event,
    Emitter<HomeDiscoveryState> emit,
  ) => _loadNearby(emit);

  Future<void> _onLoadGeneral(
    HomeDiscoveryLoadGeneral event,
    Emitter<HomeDiscoveryState> emit,
  ) => _loadGeneral(emit);

  Future<void> _onSelectCategory(
    HomeDiscoverySelectCategory event,
    Emitter<HomeDiscoveryState> emit,
  ) => _selectCategory(emit, event.category);

  Future<void> _onSearch(
    HomeDiscoverySearch event,
    Emitter<HomeDiscoveryState> emit,
  ) => _search(emit, event.query, category: event.category);

  Future<void> _onApplyFilters(
    HomeDiscoveryApplyFilters event,
    Emitter<HomeDiscoveryState> emit,
  ) => _applyFilters(emit, event.filters);

  Future<void> _onExpandRadius(
    HomeDiscoveryExpandRadius event,
    Emitter<HomeDiscoveryState> emit,
  ) => _expandRadius(emit);

  Future<void> _onOpenAppSettings(
    HomeDiscoveryOpenAppSettings event,
    Emitter<HomeDiscoveryState> emit,
  ) => _locationService.openAppSettings();

  Future<void> _onOpenLocationSettings(
    HomeDiscoveryOpenLocationSettings event,
    Emitter<HomeDiscoveryState> emit,
  ) => _locationService.openLocationSettings();

  Future<void> _onSetExperienceMode(
    HomeDiscoverySetExperienceMode event,
    Emitter<HomeDiscoveryState> emit,
  ) => _setExperienceMode(emit, event.mode, reload: event.reload);

  Future<void> _onSetCountry(
    HomeDiscoverySetCountry event,
    Emitter<HomeDiscoveryState> emit,
  ) => _setCountry(
    emit,
    countryCode: event.countryCode,
    city: event.city,
  );

  Future<void> _initialize(Emitter<HomeDiscoveryState> emit) async {
    await getIt<SafetyRepository>().refreshLocalFilters();
    if (!_open(emit)) return;
    await Future.wait([_loadCategories(emit), _seedFromProfile(emit)]);
    if (!_open(emit)) return;

    final permission = await _locationService.permissionStatus();
    if (!_open(emit)) return;
    emit(state.copyWith(permissionStatus: permission));

    if (permission == AppLocationPermissionStatus.granted) {
      await _loadNearby(emit);
      return;
    }

    await _tryResolveFromLastKnown(emit);
    if (!_open(emit)) return;
    await _loadGeneral(emit);
  }

  Future<void> _seedFromProfile(Emitter<HomeDiscoveryState> emit) async {
    final result = await _profileRepository.getMe();
    if (!_open(emit)) return;
    result.when(
      success: (profile) {
        final code = (profile.countryCode ?? '').trim().toUpperCase();
        final city = (profile.city ?? '').trim();
        if (code.isEmpty && city.isEmpty) return;
        emit(
          state.copyWith(
            countryCode: code.isNotEmpty ? code : state.countryCode,
            city: city.isNotEmpty
                ? city
                : CountryRegistration.contextForCode(
                    code.isNotEmpty ? code : state.countryCode,
                  ).city,
          ),
        );
      },
      failure: (_) {},
    );
  }

  Future<void> _loadCategories(Emitter<HomeDiscoveryState> emit) async {
    final result = await _businessCategoriesRepository.all(
      experienceMode: state.experienceMode,
    );
    if (!_open(emit)) return;
    result.when(
      success: (items) {
        final values = [
          'Top',
          ...items
              .map(
                (item) => item.code.isNotEmpty ? item.code : item.id.toString(),
              )
              .where((code) {
                final key = code.toLowerCase();
                return key != 'turismo' &&
                    key != 'tourism' &&
                    !key.contains('ubitt') &&
                    key != 'move';
              }),
        ];
        final selected = values.contains(state.selectedCategory)
            ? state.selectedCategory
            : 'Top';
        emit(state.copyWith(categories: values, selectedCategory: selected));
      },
      failure: (_) {
        if (state.categories.isEmpty) {
          emit(state.copyWith(categories: _fallbackCategories));
        }
      },
    );
  }

  Future<void> _requestLocation(Emitter<HomeDiscoveryState> emit) async {
    final permission = await _locationService.requestPermission();
    if (!_open(emit)) return;
    emit(state.copyWith(permissionStatus: permission));

    if (permission == AppLocationPermissionStatus.granted) {
      await _loadNearby(emit);
      return;
    }

    await _loadGeneral(emit);
  }

  Future<void> _loadNearby(Emitter<HomeDiscoveryState> emit) async {
    emit(state.copyWith(status: HomeDiscoveryStatus.loading, clearError: true));

    try {
      final location = await _currentOrLastKnownLocation();
      if (!_open(emit)) return;
      final resolved = await _applyResolvedPlace(emit, location);
      if (!_open(emit)) return;

      if (resolved) {
        await _clientLocationRepository.syncForRecommendations(
          city: state.city,
          countryCode: state.countryCode,
        );
        if (!_open(emit)) return;
      }

      final result = await _discoveryRepository.nearbyBusinesses(
        location: location,
        experienceMode: state.experienceMode,
        countryCode: state.countryCode,
        city: state.city,
        category: state.selectedCategory,
        kidId: getIt<SelectedKidContext>().kidId,
        filters: state.filters,
      );
      if (!_open(emit)) return;
      result.when(
        success: (businesses) => emit(
          state.copyWith(
            status: businesses.isEmpty
                ? HomeDiscoveryStatus.empty
                : HomeDiscoveryStatus.loaded,
            businesses: _closestFirst(businesses),
            usingLocation: true,
            location: location,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: HomeDiscoveryStatus.failure,
            errorMessage: UserErrorMessage.from(error),
            usingLocation: false,
          ),
        ),
      );
    } on LocationFailure catch (error) {
      if (!_open(emit)) return;
      emit(
        state.copyWith(
          permissionStatus: switch (error.type) {
            LocationFailureType.serviceDisabled =>
              AppLocationPermissionStatus.serviceDisabled,
            LocationFailureType.denied => AppLocationPermissionStatus.denied,
            LocationFailureType.deniedForever =>
              AppLocationPermissionStatus.deniedForever,
            _ => state.permissionStatus,
          },
          errorMessage: error.message,
          usingLocation: false,
        ),
      );
      await _loadGeneral(emit);
    }
  }

  Future<void> _loadGeneral(Emitter<HomeDiscoveryState> emit) async {
    emit(
      state.copyWith(
        status: HomeDiscoveryStatus.loading,
        clearError: true,
        usingLocation: false,
      ),
    );

    final result = state.selectedCategory == 'Top'
        ? await _discoveryRepository.businessesByCity(
            state.city,
            location: state.location,
            experienceMode: state.experienceMode,
            countryCode: state.countryCode,
            kidId: getIt<SelectedKidContext>().kidId,
            filters: state.filters,
          )
        : await _discoveryRepository.businessesByCategory(
            state.selectedCategory,
            location: state.location,
            experienceMode: state.experienceMode,
            countryCode: state.countryCode,
            city: state.city,
            kidId: getIt<SelectedKidContext>().kidId,
            filters: state.filters,
          );
    if (!_open(emit)) return;

    result.when(
      success: (businesses) => emit(
        state.copyWith(
          status: businesses.isEmpty
              ? HomeDiscoveryStatus.empty
              : HomeDiscoveryStatus.loaded,
          businesses: _closestFirst(businesses),
          usingLocation: false,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: HomeDiscoveryStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          usingLocation: false,
        ),
      ),
    );
  }

  Future<void> _selectCategory(
    Emitter<HomeDiscoveryState> emit,
    String category,
  ) async {
    emit(state.copyWith(selectedCategory: category));
    if (state.permissionStatus == AppLocationPermissionStatus.granted) {
      await _loadNearby(emit);
      return;
    }
    await _loadGeneral(emit);
  }

  Future<void> _search(
    Emitter<HomeDiscoveryState> emit,
    String query, {
    String? category,
  }) async {
    if (query.trim().isEmpty) {
      if (category != null && category != 'Top') {
        emit(state.copyWith(selectedCategory: category));
        await _loadGeneral(emit);
        return;
      }
      await _initialize(emit);
      return;
    }

    emit(state.copyWith(status: HomeDiscoveryStatus.loading, clearError: true));
    final location = state.location ?? await _currentOrNullLocation();
    if (!_open(emit)) return;
    if (location != null) {
      await _applyResolvedPlace(emit, location);
      if (!_open(emit)) return;
    }
    final selectedCategory = category ?? state.selectedCategory;
    final result = await _discoveryRepository.searchBusinesses(
      query,
      location: location,
      experienceMode: state.experienceMode,
      countryCode: state.countryCode,
      city: state.city,
      category: selectedCategory == 'Top' ? null : selectedCategory,
      kidId: getIt<SelectedKidContext>().kidId,
      filters: state.filters,
    );
    if (!_open(emit)) return;
    result.when(
      success: (businesses) => emit(
        state.copyWith(
          status: businesses.isEmpty
              ? HomeDiscoveryStatus.empty
              : HomeDiscoveryStatus.loaded,
          businesses: _closestFirst(businesses),
          usingLocation: location != null,
          location: location,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: HomeDiscoveryStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _applyFilters(
    Emitter<HomeDiscoveryState> emit,
    DiscoverySmartFilters filters,
  ) async {
    emit(state.copyWith(filters: filters));
    await _reloadResults(emit);
  }

  Future<void> _expandRadius(Emitter<HomeDiscoveryState> emit) async {
    await _applyFilters(emit, state.filters.withExpandedRadius());
  }

  Future<void> _setExperienceMode(
    Emitter<HomeDiscoveryState> emit,
    ExperienceMode mode, {
    bool reload = true,
  }) async {
    if (state.experienceMode == mode) {
      return;
    }
    emit(state.copyWith(experienceMode: mode, selectedCategory: 'Top'));
    if (!reload) {
      return;
    }
    await _loadCategories(emit);
    if (!_open(emit)) return;
    await _reloadResults(emit);
  }

  Future<void> _setCountry(
    Emitter<HomeDiscoveryState> emit, {
    required String countryCode,
    required String city,
  }) async {
    emit(state.copyWith(countryCode: countryCode, city: city));
    await _loadGeneral(emit);
  }

  Future<void> _reloadResults(Emitter<HomeDiscoveryState> emit) async {
    if (state.permissionStatus == AppLocationPermissionStatus.granted) {
      await _loadNearby(emit);
      return;
    }
    await _loadGeneral(emit);
  }

  Future<void> _tryResolveFromLastKnown(Emitter<HomeDiscoveryState> emit) async {
    try {
      final last = await _locationService.lastKnownLocation();
      if (!_open(emit)) return;
      if (last != null) {
        await _applyResolvedPlace(emit, last);
      }
    } catch (_) {}
  }

  /// Resuelve país/ciudad desde GPS. Devuelve true si pudo resolver país real.
  Future<bool> _applyResolvedPlace(
    Emitter<HomeDiscoveryState> emit,
    AppLocation location,
  ) async {
    final result = await _geoRepository.reverse(
      latitude: location.latitude,
      longitude: location.longitude,
    );
    if (!_open(emit)) return false;

    String? code;
    String? city;

    result.when(
      success: (geo) {
        code = CountryRegistration.resolveCountryCodeFromGeo(
          country: geo.country,
          city: geo.city,
        );
        if ((geo.city?.trim().isNotEmpty ?? false)) {
          city = geo.city!.trim();
        }
      },
      failure: (_) {},
    );

    code ??= CountryRegistration.inferCountryCodeFromCoordinates(
      latitude: location.latitude,
      longitude: location.longitude,
    );

    if (code == null) {
      emit(state.copyWith(location: location));
      return false;
    }

    final resolvedCity = (city != null && city!.isNotEmpty)
        ? city!
        : CountryRegistration.contextForCode(code!).city;

    emit(
      state.copyWith(countryCode: code, city: resolvedCity, location: location),
    );
    return true;
  }

  Future<AppLocation> _currentOrLastKnownLocation() async {
    try {
      return await _locationService.currentLocation();
    } on LocationFailure {
      final last = await _locationService.lastKnownLocation();
      if (last != null) {
        return last;
      }
      rethrow;
    }
  }

  Future<AppLocation?> _currentOrNullLocation() async {
    try {
      return await _currentOrLastKnownLocation();
    } catch (_) {
      return state.location;
    }
  }

  List<BusinessSummary> _closestFirst(List<BusinessSummary> businesses) {
    final sorted = [...businesses];
    sorted.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return sorted;
  }
}
