import 'dart:math' as math;

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../domain/models/ticket_models.dart';
import '../../domain/repositories/tickets_repository.dart';
import 'tickets_catalog_event.dart';
import 'tickets_catalog_state.dart';

export 'tickets_catalog_event.dart';

class TicketsCatalogBloc
    extends Bloc<TicketsCatalogEvent, TicketsCatalogState> {
  TicketsCatalogBloc(this._repository, {required LocationService location})
    : _location = location,
      super(const TicketsCatalogState()) {
    on<TicketsCatalogLoad>(_onLoad, transformer: restartable());
  }

  final TicketsRepository _repository;
  final LocationService _location;

  Future<void> _onLoad(
    TicketsCatalogLoad event,
    Emitter<TicketsCatalogState> emit,
  ) async {
    emit(
      TicketsCatalogState(
        status: TicketsCatalogStatus.loading,
        category: event.category,
        country: event.country,
        city: event.city,
      ),
    );

    double? lat;
    double? lng;
    try {
      final location = await _location.currentLocation();
      lat = location.latitude;
      lng = location.longitude;
    } catch (_) {}
    if (isClosed || emit.isDone) return;

    final pageResult = await _repository.events(
      category: event.category?.apiValue,
      city: event.city,
      country: event.country,
      page: 1,
      pageSize: 40,
      latitude: lat,
      longitude: lng,
    );
    if (isClosed || emit.isDone) return;
    final highlightsResult = await _repository.highlights();
    if (isClosed || emit.isDone) return;
    final nearbyResult = lat != null && lng != null
        ? await _repository.nearby(lat: lat, lng: lng)
        : null;
    if (isClosed || emit.isDone) return;
    final recommendResult = await _repository.recommend(lat: lat, lng: lng);
    if (isClosed || emit.isDone) return;

    final errors = <String>[];
    final page = pageResult.when(
      success: (value) => value,
      failure: (error) {
        errors.add(UserErrorMessage.from(error));
        return const TicketEventsPage(
          page: 1,
          pageSize: 40,
          total: 0,
          items: [],
        );
      },
    );
    final highlights = highlightsResult.when(
      success: (value) => value,
      failure: (_) => const <TicketEventSummary>[],
    );
    final nearby =
        nearbyResult?.when(
          success: (value) => value,
          failure: (_) => const <TicketEventSummary>[],
        ) ??
        const <TicketEventSummary>[];
    final recommended = recommendResult.when(
      success: (value) => value,
      failure: (_) => const <TicketEventSummary>[],
    );

    if (errors.isNotEmpty &&
        page.items.isEmpty &&
        highlights.isEmpty &&
        nearby.isEmpty) {
      emit(
        TicketsCatalogState(
          status: TicketsCatalogStatus.failure,
          category: event.category,
          country: event.country,
          city: event.city,
          errorMessage: errors.first,
        ),
      );
      return;
    }

    final preparedEvents = _prepare(
      page.items,
      country: event.country,
      city: event.city,
      lat: lat,
      lng: lng,
    );
    final preparedHighlights = _prepare(
      highlights,
      country: event.country,
      city: event.city,
      lat: lat,
      lng: lng,
    );
    final preparedNearby = _prepare(
      nearby,
      country: event.country,
      city: event.city,
      lat: lat,
      lng: lng,
    );
    final preparedRecommended = _prepare(
      recommended,
      country: event.country,
      city: event.city,
      lat: lat,
      lng: lng,
    );

    final next = TicketsCatalogState(
      status:
          preparedEvents.isEmpty &&
              preparedHighlights.isEmpty &&
              preparedNearby.isEmpty &&
              preparedRecommended.isEmpty
          ? TicketsCatalogStatus.empty
          : TicketsCatalogStatus.loaded,
      category: event.category,
      country: event.country,
      city: event.city,
      events: preparedEvents,
      highlights: preparedHighlights,
      nearby: preparedNearby,
      recommended: preparedRecommended,
    );
    emit(next);
  }

  List<TicketEventSummary> _prepare(
    List<TicketEventSummary> items, {
    required String? country,
    required String? city,
    required double? lat,
    required double? lng,
  }) {
    final filtered = items.where((event) {
      if (country != null &&
          event.inferredCountryCode != null &&
          event.inferredCountryCode != country) {
        return false;
      }
      if (city != null &&
          (event.city ?? '').toLowerCase() != city.toLowerCase()) {
        return false;
      }
      return true;
    }).toList();
    filtered.sort((a, b) {
      final da = _distanceKm(a, lat, lng);
      final db = _distanceKm(b, lat, lng);
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });
    return filtered;
  }

  double? _distanceKm(TicketEventSummary event, double? lat, double? lng) {
    if (event.distanceKm != null) return event.distanceKm;
    if (lat == null ||
        lng == null ||
        event.latitude == null ||
        event.longitude == null) {
      return null;
    }
    const earth = 6371.0;
    final dLat = _rad(event.latitude! - lat);
    final dLng = _rad(event.longitude! - lng);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat)) *
            math.cos(_rad(event.latitude!)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earth * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  double _rad(double degrees) => degrees * math.pi / 180;
}
