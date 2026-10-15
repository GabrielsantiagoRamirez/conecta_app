import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/geo/geo_repository.dart';

sealed class GeoPreviewEvent {
  const GeoPreviewEvent();
}

final class GeoPreviewResolve extends GeoPreviewEvent {
  const GeoPreviewResolve({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

class GeoPreviewState {
  const GeoPreviewState({
    this.loading = true,
    this.address,
    this.mapsUrl,
  });

  final bool loading;
  final String? address;
  final String? mapsUrl;

  GeoPreviewState copyWith({
    bool? loading,
    String? address,
    String? mapsUrl,
    bool clearMapsUrl = false,
  }) => GeoPreviewState(
    loading: loading ?? this.loading,
    address: address ?? this.address,
    mapsUrl: clearMapsUrl ? null : mapsUrl ?? this.mapsUrl,
  );
}

class GeoPreviewBloc extends Bloc<GeoPreviewEvent, GeoPreviewState> {
  GeoPreviewBloc(this._geo) : super(const GeoPreviewState()) {
    on<GeoPreviewResolve>(_onResolve, transformer: restartable());
  }

  final GeoRepository _geo;

  Future<void> _onResolve(
    GeoPreviewResolve event,
    Emitter<GeoPreviewState> emit,
  ) async {
    emit(state.copyWith(loading: true));
    final result = await _geo.reverse(
      latitude: event.latitude,
      longitude: event.longitude,
    );
    if (isClosed || emit.isDone) return;
    final fallback =
        '${event.latitude.toStringAsFixed(4)}, ${event.longitude.toStringAsFixed(4)}';
    result.when(
      success: (geo) => emit(
        state.copyWith(
          loading: false,
          address: geo.displayLine.isNotEmpty ? geo.displayLine : fallback,
          mapsUrl: geo.mapsUrl,
          clearMapsUrl: geo.mapsUrl == null || geo.mapsUrl!.isEmpty,
        ),
      ),
      failure: (_) => emit(
        state.copyWith(loading: false, address: fallback, clearMapsUrl: true),
      ),
    );
  }
}
