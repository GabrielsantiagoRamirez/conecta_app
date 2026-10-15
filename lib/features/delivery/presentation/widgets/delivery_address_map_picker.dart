import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/geo/geo_repository.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/map_gesture_recognizers.dart';
import '../bloc/delivery_address_map_bloc.dart';

/// Selector de dirección estilo Rappi: mapa con pin central + búsqueda.
class DeliveryAddressMapPicker extends StatelessWidget {
  const DeliveryAddressMapPicker({
    required this.initialPosition,
    this.height = 280,
    this.onChanged,
    super.key,
  });

  final LatLng initialPosition;
  final double height;
  final void Function(LatLng position, String address)? onChanged;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        DeliveryAddressMapBloc(
          getIt<GeoRepository>(),
          locationService: getIt<LocationService>(),
        )..add(
          DeliveryAddressReverseRequested(
            latitude: initialPosition.latitude,
            longitude: initialPosition.longitude,
          ),
        ),
    child: _DeliveryAddressMapPickerView(
      initialPosition: initialPosition,
      height: height,
      onChanged: onChanged,
    ),
  );
}

class _DeliveryAddressMapPickerView extends StatefulWidget {
  const _DeliveryAddressMapPickerView({
    required this.initialPosition,
    required this.height,
    this.onChanged,
  });

  final LatLng initialPosition;
  final double height;
  final void Function(LatLng position, String address)? onChanged;

  @override
  State<_DeliveryAddressMapPickerView> createState() =>
      _DeliveryAddressMapPickerViewState();
}

class _DeliveryAddressMapPickerViewState
    extends State<_DeliveryAddressMapPickerView> {
  final _searchController = TextEditingController();
  GoogleMapController? _mapController;
  Timer? _debounce;
  int _seenAddress = 0;
  int _seenCamera = 0;
  int _seenNotice = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      context.read<DeliveryAddressMapBloc>().add(
        DeliveryAddressSearchRequested(value),
      );
    });
  }

  Future<void> _onState(DeliveryAddressMapState state) async {
    if (state.noticeNonce != _seenNotice) {
      _seenNotice = state.noticeNonce;
      final notice = state.notice;
      if (notice != null && notice.isNotEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      }
    }
    if (state.cameraNonce != _seenCamera) {
      _seenCamera = state.cameraNonce;
      final lat = state.cameraLatitude;
      final lng = state.cameraLongitude;
      if (lat != null && lng != null) {
        final target = LatLng(lat, lng);
        await _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(target, 16),
        );
        if (!mounted) return;
        context.read<DeliveryAddressMapBloc>().add(
          DeliveryAddressReverseRequested(latitude: lat, longitude: lng),
        );
      }
    }
    if (state.addressNonce != _seenAddress) {
      _seenAddress = state.addressNonce;
      if (state.notifyParent &&
          state.latitude != null &&
          state.longitude != null) {
        widget.onChanged?.call(
          LatLng(state.latitude!, state.longitude!),
          state.address,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DeliveryAddressMapBloc, DeliveryAddressMapState>(
      listenWhen: (previous, current) =>
          previous.addressNonce != current.addressNonce ||
          previous.cameraNonce != current.cameraNonce ||
          previous.noticeNonce != current.noticeNonce,
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Buscar dirección',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: state.searching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: () =>
                            context.read<DeliveryAddressMapBloc>().add(
                              DeliveryAddressSearchRequested(
                                _searchController.text,
                              ),
                            ),
                      ),
              ),
              onSubmitted: (value) => context
                  .read<DeliveryAddressMapBloc>()
                  .add(DeliveryAddressSearchRequested(value)),
              onChanged: _onSearchChanged,
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: widget.height,
              child: Stack(
                children: [
                  GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: widget.initialPosition,
                      zoom: 15,
                    ),
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    gestureRecognizers: mapEagerGestureRecognizers,
                    onMapCreated: (controller) => _mapController = controller,
                    onCameraIdle: () async {
                      final controller = _mapController;
                      if (controller == null) return;
                      final bounds = await controller.getVisibleRegion();
                      final lat =
                          (bounds.northeast.latitude +
                              bounds.southwest.latitude) /
                          2;
                      final lng =
                          (bounds.northeast.longitude +
                              bounds.southwest.longitude) /
                          2;
                      if (!context.mounted) return;
                      context.read<DeliveryAddressMapBloc>().add(
                        DeliveryAddressReverseRequested(
                          latitude: lat,
                          longitude: lng,
                        ),
                      );
                    },
                  ),
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 36),
                      child: Icon(
                        Icons.location_on,
                        size: 42,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                  Positioned(
                    right: AppSpacing.sm,
                    bottom: AppSpacing.sm,
                    child: FloatingActionButton.small(
                      heroTag: 'delivery-map-my-location',
                      onPressed: () => context
                          .read<DeliveryAddressMapBloc>()
                          .add(const DeliveryAddressMyLocationRequested()),
                      child: const Icon(Icons.my_location),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              state.loadingAddress
                  ? 'Obteniendo dirección…'
                  : (state.address.isEmpty
                        ? 'Mueve el mapa al punto de entrega'
                        : state.address),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: CiervoButton(
                label: 'Usar mi ubicación',
                icon: Icons.my_location,
                variant: CiervoButtonVariant.secondary,
                onPressed: () => context.read<DeliveryAddressMapBloc>().add(
                  const DeliveryAddressMyLocationRequested(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
