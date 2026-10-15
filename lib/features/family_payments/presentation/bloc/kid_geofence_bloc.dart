import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_permission_status.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/kid_parental_rules.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class KidGeofenceEvent {
  const KidGeofenceEvent();
}

final class KidGeofenceStarted extends KidGeofenceEvent {
  const KidGeofenceStarted();
}

final class KidGeofenceLocationRequested extends KidGeofenceEvent {
  const KidGeofenceLocationRequested({this.silent = false});

  final bool silent;
}

final class KidGeofenceSaveRequested extends KidGeofenceEvent {
  const KidGeofenceSaveRequested({
    required this.enabled,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
  });

  final bool enabled;
  final double latitude;
  final double longitude;
  final double radiusMeters;
}

enum KidGeofenceStatus { initial, loading, ready, failure }

class KidGeofenceState {
  const KidGeofenceState({
    this.status = KidGeofenceStatus.initial,
    this.saving = false,
    this.enabled = false,
    this.latitude,
    this.longitude,
    this.radiusMeters = 500,
    this.formNonce = 0,
    this.locationNonce = 0,
    this.errorMessage,
    this.notice,
    this.noticeNonce = 0,
  });

  final KidGeofenceStatus status;
  final bool saving;
  final bool enabled;
  final double? latitude;
  final double? longitude;
  final double radiusMeters;
  final int formNonce;
  final int locationNonce;
  final String? errorMessage;
  final String? notice;
  final int noticeNonce;

  KidGeofenceState copyWith({
    KidGeofenceStatus? status,
    bool? saving,
    bool? enabled,
    double? latitude,
    double? longitude,
    double? radiusMeters,
    int? formNonce,
    int? locationNonce,
    String? errorMessage,
    String? notice,
    int? noticeNonce,
    bool clearCenter = false,
    bool clearError = false,
    bool clearNotice = false,
  }) {
    return KidGeofenceState(
      status: status ?? this.status,
      saving: saving ?? this.saving,
      enabled: enabled ?? this.enabled,
      latitude: clearCenter ? null : latitude ?? this.latitude,
      longitude: clearCenter ? null : longitude ?? this.longitude,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      formNonce: formNonce ?? this.formNonce,
      locationNonce: locationNonce ?? this.locationNonce,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeNonce: noticeNonce ?? this.noticeNonce,
    );
  }
}

class _FenceLocation {
  const _FenceLocation({this.latitude, this.longitude, this.notice});

  final double? latitude;
  final double? longitude;
  final String? notice;
}

class KidGeofenceBloc extends Bloc<KidGeofenceEvent, KidGeofenceState> {
  KidGeofenceBloc(this._repository, this.kidId, this._location)
    : super(const KidGeofenceState()) {
    on<KidGeofenceStarted>(_onStarted);
    on<KidGeofenceLocationRequested>(_onLocation);
    on<KidGeofenceSaveRequested>(_onSave, transformer: droppable());
  }

  final FamilyPaymentsRepository _repository;
  final String kidId;
  final LocationService _location;

  Future<void> _onStarted(
    KidGeofenceStarted event,
    Emitter<KidGeofenceState> emit,
  ) async {
    emit(
      state.copyWith(
        status: KidGeofenceStatus.loading,
        clearError: true,
        clearNotice: true,
      ),
    );
    final result = await _repository.kidGeofence(kidId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Failure(:final error):
        emit(
          state.copyWith(
            status: KidGeofenceStatus.failure,
            saving: false,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      case Success(:final value):
        var latitude = value.latitude;
        var longitude = value.longitude;
        if (latitude == null || longitude == null) {
          final point = await _readLocation(silent: true, emit: emit);
          if (isClosed || emit.isDone) return;
          latitude = point.latitude;
          longitude = point.longitude;
        }
        final hasCenter = latitude != null && longitude != null;
        emit(
          state.copyWith(
            status: KidGeofenceStatus.ready,
            saving: false,
            enabled: value.enabled,
            latitude: latitude,
            longitude: longitude,
            clearCenter: !hasCenter,
            radiusMeters: value.radiusMeters ?? 500,
            formNonce: state.formNonce + 1,
            clearError: true,
          ),
        );
    }
  }

  Future<void> _onLocation(
    KidGeofenceLocationRequested event,
    Emitter<KidGeofenceState> emit,
  ) async {
    final point = await _readLocation(silent: event.silent, emit: emit);
    if (isClosed || emit.isDone) return;
    final notice = point.notice;
    if (notice != null) {
      emit(state.copyWith(notice: notice, noticeNonce: state.noticeNonce + 1));
      return;
    }
    final latitude = point.latitude;
    final longitude = point.longitude;
    if (latitude == null || longitude == null) return;
    emit(
      state.copyWith(
        latitude: latitude,
        longitude: longitude,
        locationNonce: state.locationNonce + 1,
      ),
    );
  }

  Future<void> _onSave(
    KidGeofenceSaveRequested event,
    Emitter<KidGeofenceState> emit,
  ) async {
    emit(state.copyWith(saving: true, clearNotice: true));
    final result = await _repository.saveKidGeofence(
      kidId: kidId,
      geofence: KidGeofenceRules(
        enabled: event.enabled,
        latitude: event.latitude,
        longitude: event.longitude,
        radiusMeters: event.radiusMeters,
      ),
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success():
        emit(
          state.copyWith(
            saving: false,
            notice: 'Geocerca guardada.',
            noticeNonce: state.noticeNonce + 1,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            saving: false,
            notice: UserErrorMessage.from(error),
            noticeNonce: state.noticeNonce + 1,
          ),
        );
    }
  }

  Future<_FenceLocation> _readLocation({
    required bool silent,
    required Emitter<KidGeofenceState> emit,
  }) async {
    var status = await _location.permissionStatus();
    if (isClosed || emit.isDone) return const _FenceLocation();
    if (status != AppLocationPermissionStatus.granted) {
      status = await _location.requestPermission();
      if (isClosed || emit.isDone) return const _FenceLocation();
    }
    if (status != AppLocationPermissionStatus.granted) {
      return _FenceLocation(
        notice: silent ? null : 'Activa la ubicación para continuar.',
      );
    }
    try {
      final location = await _location.currentLocation();
      if (isClosed || emit.isDone) return const _FenceLocation();
      return _FenceLocation(
        latitude: location.latitude,
        longitude: location.longitude,
      );
    } catch (_) {
      if (isClosed || emit.isDone) return const _FenceLocation();
      return _FenceLocation(
        notice: silent ? null : 'No pudimos obtener tu ubicación.',
      );
    }
  }
}
