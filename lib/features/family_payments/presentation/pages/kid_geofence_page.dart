import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../../shared/widgets/map_gesture_recognizers.dart';
import '../../domain/repositories/family_payments_repository.dart';
import '../bloc/kid_geofence_bloc.dart';

class KidGeofencePage extends StatelessWidget {
  const KidGeofencePage({required this.kidId, super.key});

  final String kidId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidGeofenceBloc(
        getIt<FamilyPaymentsRepository>(),
        kidId,
        getIt<LocationService>(),
      )..add(const KidGeofenceStarted()),
      child: const _KidGeofenceView(),
    );
  }
}

class _KidGeofenceView extends StatefulWidget {
  const _KidGeofenceView();

  @override
  State<_KidGeofenceView> createState() => _KidGeofenceViewState();
}

class _KidGeofenceViewState extends State<_KidGeofenceView> {
  bool _enabled = false;
  double _radius = 500;
  LatLng? _center;
  int _seenForm = 0;
  int _seenLocation = 0;
  int _seenNotice = 0;

  void _onState(KidGeofenceState state) {
    if (state.formNonce != _seenForm &&
        state.status == KidGeofenceStatus.ready) {
      _seenForm = state.formNonce;
      _enabled = state.enabled;
      _radius = state.radiusMeters;
      _center = _point(state.latitude, state.longitude);
    }
    if (state.locationNonce != _seenLocation) {
      _seenLocation = state.locationNonce;
      final point = _point(state.latitude, state.longitude);
      if (point != null) _center = point;
    }
    if (state.noticeNonce != _seenNotice) {
      _seenNotice = state.noticeNonce;
      final notice = state.notice;
      if (notice != null && notice.isNotEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      }
    }
  }

  LatLng? _point(double? latitude, double? longitude) {
    if (latitude == null || longitude == null) return null;
    return LatLng(latitude, longitude);
  }

  void _save(BuildContext context) {
    final center = _center;
    if (center == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona un centro en el mapa.')),
      );
      return;
    }
    context.read<KidGeofenceBloc>().add(
      KidGeofenceSaveRequested(
        enabled: _enabled,
        latitude: center.latitude,
        longitude: center.longitude,
        radiusMeters: _radius,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidGeofenceBloc, KidGeofenceState>(
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        final loading =
            state.status == KidGeofenceStatus.initial ||
            state.status == KidGeofenceStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Geocerca')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 3),
                )
              : state.status == KidGeofenceStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar la geocerca',
                    description: state.errorMessage ?? '',
                    onRetry: () => context.read<KidGeofenceBloc>().add(
                      const KidGeofenceStarted(),
                    ),
                  ),
                )
              : ListView(
                  padding: pagePaddingOf(context),
                  children: [
                    CiervoCard(
                      child: SwitchListTile(
                        title: const Text('Geocerca activa'),
                        subtitle: const Text(
                          'Solo permite pagos dentro de la zona segura.',
                        ),
                        value: _enabled,
                        onChanged: (value) => setState(() => _enabled = value),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 260,
                            child: _center == null
                                ? const Center(
                                    child: Text('Selecciona un centro'),
                                  )
                                : GoogleMap(
                                    initialCameraPosition: CameraPosition(
                                      target: _center!,
                                      zoom: 14,
                                    ),
                                    circles: {
                                      Circle(
                                        circleId: const CircleId('geofence'),
                                        center: _center!,
                                        radius: _radius,
                                        fillColor: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: 0.15),
                                        strokeColor: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      ),
                                    },
                                    onTap: (position) =>
                                        setState(() => _center = position),
                                    gestureRecognizers:
                                        mapEagerGestureRecognizers,
                                    markers: {
                                      Marker(
                                        markerId: const MarkerId('center'),
                                        position: _center!,
                                      ),
                                    },
                                  ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          OutlinedButton.icon(
                            onPressed: () => context
                                .read<KidGeofenceBloc>()
                                .add(const KidGeofenceLocationRequested()),
                            icon: const Icon(Icons.my_location),
                            label: const Text('Usar mi ubicación'),
                          ),
                          Text('Radio: ${_radius.toStringAsFixed(0)} m'),
                          Slider(
                            value: _radius,
                            min: 100,
                            max: 5000,
                            divisions: 49,
                            label: '${_radius.toStringAsFixed(0)} m',
                            onChanged: (value) =>
                                setState(() => _radius = value),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    CiervoButton(
                      label: state.saving ? 'Guardando...' : 'Guardar geocerca',
                      icon: Icons.save_outlined,
                      state: state.saving
                          ? CiervoButtonState.loading
                          : CiervoButtonState.normal,
                      onPressed: state.saving ? null : () => _save(context),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
