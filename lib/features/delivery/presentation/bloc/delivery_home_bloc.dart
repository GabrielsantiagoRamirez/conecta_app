import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../domain/repositories/delivery_repository.dart';
import 'delivery_home_event.dart';
import 'delivery_home_state.dart';

export 'delivery_home_event.dart';
export 'delivery_home_state.dart';

class DeliveryHomeBloc extends Bloc<DeliveryHomeEvent, DeliveryHomeState> {
  DeliveryHomeBloc(this._repository, {required LocationService locationService})
    : _locationService = locationService,
      super(const DeliveryHomeState()) {
    on<DeliveryHomeStarted>(_onStarted, transformer: restartable());
    on<DeliveryHomeSetOnline>(_onSetOnline, transformer: droppable());
    on<DeliveryHomeUpdateLocation>(_onUpdateLocation, transformer: droppable());
  }

  final DeliveryRepository _repository;
  final LocationService _locationService;
  int _noticeNonce = 0;

  Future<void> _onStarted(
    DeliveryHomeStarted event,
    Emitter<DeliveryHomeState> emit,
  ) async {
    try {
      await _load(emit);
    } finally {
      if (event.completer != null && !event.completer!.isCompleted) {
        event.completer!.complete();
      }
    }
  }

  Future<void> _load(Emitter<DeliveryHomeState> emit) async {
    emit(state.copyWith(status: DeliveryHomeStatus.loading, clearError: true));
    final result = await _repository.me();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(
        state.copyWith(status: DeliveryHomeStatus.loaded, profile: value),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: DeliveryHomeStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onSetOnline(
    DeliveryHomeSetOnline event,
    Emitter<DeliveryHomeState> emit,
  ) async {
    emit(state.copyWith(acting: true));
    final result = await _repository.setOnline(event.online);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (profile) => emit(
        state.copyWith(
          acting: false,
          profile: profile,
          status: DeliveryHomeStatus.loaded,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          acting: false,
          notice: DeliveryHomeNotice(
            nonce: ++_noticeNonce,
            message: UserErrorMessage.from(error),
          ),
        ),
      ),
    );
  }

  Future<void> _onUpdateLocation(
    DeliveryHomeUpdateLocation event,
    Emitter<DeliveryHomeState> emit,
  ) async {
    emit(state.copyWith(acting: true));
    try {
      var permission = await _locationService.permissionStatus();
      if (isClosed || emit.isDone) return;
      if (permission.name != 'granted') {
        permission = await _locationService.requestPermission();
        if (isClosed || emit.isDone) return;
      }
      final location = await _locationService.currentLocation();
      if (isClosed || emit.isDone) return;
      final result = await _repository.updateLocation(
        location.latitude,
        location.longitude,
        location.accuracy,
      );
      if (isClosed || emit.isDone) return;
      var failed = false;
      String? message;
      result.when(
        success: (_) {},
        failure: (error) {
          failed = true;
          message = UserErrorMessage.from(error);
        },
      );
      emit(state.copyWith(acting: false));
      if (failed) {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            notice: DeliveryHomeNotice(
              nonce: ++_noticeNonce,
              message: message ?? 'No pudimos actualizar tu ubicación.',
            ),
          ),
        );
        return;
      }
      await _load(emit);
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          acting: false,
          notice: DeliveryHomeNotice(
            nonce: ++_noticeNonce,
            message: UserErrorMessage.from(error),
          ),
        ),
      );
    }
  }
}
