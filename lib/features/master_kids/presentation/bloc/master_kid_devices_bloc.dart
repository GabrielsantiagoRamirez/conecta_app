import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';

sealed class MasterKidDevicesEvent {
  const MasterKidDevicesEvent();
}

final class MasterKidDevicesStarted extends MasterKidDevicesEvent {
  const MasterKidDevicesStarted();
}

final class MasterKidDevicesSubmitted extends MasterKidDevicesEvent {
  const MasterKidDevicesSubmitted(this.change);

  final MasterKidDevicesChange change;
}

sealed class MasterKidDevicesChange {
  const MasterKidDevicesChange();
}

final class MasterKidDevicesApprove extends MasterKidDevicesChange {
  const MasterKidDevicesApprove(this.registrationId);

  final int registrationId;
}

final class MasterKidDevicesRevoke extends MasterKidDevicesChange {
  const MasterKidDevicesRevoke(this.registrationId);

  final int registrationId;
}

final class MasterKidDevicesRegister extends MasterKidDevicesChange {
  const MasterKidDevicesRegister(this.command);

  final RegisterKidDeviceCommand command;
}

class MasterKidDevicesState {
  const MasterKidDevicesState({this.busy = true, this.devices, this.error});

  final bool busy;
  final List<KidDeviceRegistration>? devices;
  final String? error;

  MasterKidDevicesState copyWith({
    bool? busy,
    List<KidDeviceRegistration>? devices,
    String? error,
    bool clearError = false,
  }) {
    return MasterKidDevicesState(
      busy: busy ?? this.busy,
      devices: devices ?? this.devices,
      error: clearError ? null : error ?? this.error,
    );
  }
}

class MasterKidDevicesBloc
    extends Bloc<MasterKidDevicesEvent, MasterKidDevicesState> {
  MasterKidDevicesBloc(this._repository, this.kidId)
    : super(const MasterKidDevicesState()) {
    on<MasterKidDevicesStarted>(_onStarted, transformer: restartable());
    on<MasterKidDevicesSubmitted>(_onSubmitted, transformer: droppable());
  }

  final MasterKidsRepository _repository;
  final int kidId;

  Future<void> _onStarted(
    MasterKidDevicesStarted event,
    Emitter<MasterKidDevicesState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.devices(kidId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(busy: false, devices: value, clearError: true));
      case Failure(:final error):
        emit(state.copyWith(busy: false, error: error.toString()));
    }
  }

  Future<void> _onSubmitted(
    MasterKidDevicesSubmitted event,
    Emitter<MasterKidDevicesState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final failure = await _apply(event.change);
    if (isClosed || emit.isDone) return;
    if (failure != null) {
      emit(state.copyWith(busy: false, error: failure));
      return;
    }
    final result = await _repository.devices(kidId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(busy: false, devices: value, clearError: true));
      case Failure(:final error):
        emit(state.copyWith(busy: false, error: error.toString()));
    }
  }

  Future<String?> _apply(MasterKidDevicesChange change) async {
    switch (change) {
      case MasterKidDevicesApprove(:final registrationId):
        return _failure(await _repository.approveDevice(kidId, registrationId));
      case MasterKidDevicesRevoke(:final registrationId):
        return _failure(await _repository.revokeDevice(kidId, registrationId));
      case MasterKidDevicesRegister(:final command):
        return _failure(await _repository.registerDevice(kidId, command));
    }
  }

  String? _failure<T>(Result<T> result) => switch (result) {
    Success() => null,
    Failure(:final error) => error.toString(),
  };
}
