import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/geo/geo_repository.dart';
import '../../../../core/location/location_permission_status.dart';
import '../../../../core/location/location_service.dart';
import 'delivery_address_map_event.dart';
import 'delivery_address_map_state.dart';

export 'delivery_address_map_event.dart';
export 'delivery_address_map_state.dart';

class DeliveryAddressMapBloc
    extends Bloc<DeliveryAddressMapEvent, DeliveryAddressMapState> {
  DeliveryAddressMapBloc(this._geo, {required LocationService locationService})
    : _locationService = locationService,
      super(const DeliveryAddressMapState()) {
    on<DeliveryAddressReverseRequested>(_onReverse, transformer: restartable());
    on<DeliveryAddressSearchRequested>(_onSearch, transformer: restartable());
    on<DeliveryAddressMyLocationRequested>(
      _onMyLocation,
      transformer: restartable(),
    );
  }

  final GeoRepository _geo;
  final LocationService _locationService;
  int _addressNonce = 0;
  int _cameraNonce = 0;
  int _noticeNonce = 0;

  Future<void> _onReverse(
    DeliveryAddressReverseRequested event,
    Emitter<DeliveryAddressMapState> emit,
  ) async {
    emit(state.copyWith(loadingAddress: true));
    final result = await _geo.reverse(
      latitude: event.latitude,
      longitude: event.longitude,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (geo) {
        final line = geo.displayLine.isNotEmpty
            ? geo.displayLine
            : (geo.formattedAddress ?? '');
        emit(
          state.copyWith(
            latitude: event.latitude,
            longitude: event.longitude,
            address: line,
            loadingAddress: false,
            notifyParent: true,
            addressNonce: ++_addressNonce,
          ),
        );
      },
      failure: (_) => emit(
        state.copyWith(
          latitude: event.latitude,
          longitude: event.longitude,
          address:
              '${event.latitude.toStringAsFixed(5)}, ${event.longitude.toStringAsFixed(5)}',
          loadingAddress: false,
          notifyParent: false,
          addressNonce: ++_addressNonce,
        ),
      ),
    );
  }

  Future<void> _onSearch(
    DeliveryAddressSearchRequested event,
    Emitter<DeliveryAddressMapState> emit,
  ) async {
    final query = event.query.trim();
    if (query.length < 4) return;
    emit(state.copyWith(searching: true));
    final result = await _geo.geocodeAddress(query);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (geo) {
        final lat = geo.latitude;
        final lng = geo.longitude;
        if (lat == null || lng == null) {
          emit(
            state.copyWith(
              searching: false,
              notice: 'No encontramos coordenadas para esa dirección.',
              noticeNonce: ++_noticeNonce,
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            searching: false,
            cameraLatitude: lat,
            cameraLongitude: lng,
            cameraNonce: ++_cameraNonce,
          ),
        );
      },
      failure: (_) => emit(
        state.copyWith(
          searching: false,
          notice: 'No encontramos esa dirección.',
          noticeNonce: ++_noticeNonce,
        ),
      ),
    );
  }

  Future<void> _onMyLocation(
    DeliveryAddressMyLocationRequested event,
    Emitter<DeliveryAddressMapState> emit,
  ) async {
    var status = await _locationService.permissionStatus();
    if (isClosed || emit.isDone) return;
    if (status != AppLocationPermissionStatus.granted) {
      status = await _locationService.requestPermission();
      if (isClosed || emit.isDone) return;
    }
    if (status != AppLocationPermissionStatus.granted) {
      emit(
        state.copyWith(
          notice: 'Activa la ubicación para continuar.',
          noticeNonce: ++_noticeNonce,
        ),
      );
      return;
    }
    try {
      final location = await _locationService.currentLocation();
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          cameraLatitude: location.latitude,
          cameraLongitude: location.longitude,
          cameraNonce: ++_cameraNonce,
        ),
      );
    } catch (_) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          notice: 'No pudimos obtener tu ubicación.',
          noticeNonce: ++_noticeNonce,
        ),
      );
    }
  }
}
