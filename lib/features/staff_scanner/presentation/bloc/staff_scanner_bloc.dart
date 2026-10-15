import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../data/staff_scanner_repository.dart';
import '../../domain/entities/staff_scanner_models.dart';

sealed class StaffScannerEvent {
  const StaffScannerEvent();
}

final class StaffScannerPermissionsStarted extends StaffScannerEvent {
  const StaffScannerPermissionsStarted();
}

final class StaffScannerHistoryStarted extends StaffScannerEvent {
  const StaffScannerHistoryStarted();
}

final class StaffScannerValidate extends StaffScannerEvent {
  const StaffScannerValidate(this.payload);

  final String payload;
}

final class StaffScannerRedeem extends StaffScannerEvent {
  const StaffScannerRedeem();
}

final class StaffScannerReset extends StaffScannerEvent {
  const StaffScannerReset();
}

final class StaffScannerLogout extends StaffScannerEvent {
  const StaffScannerLogout();
}

enum StaffScannerStatus { initial, loading, ready, failure }

class StaffScannerState {
  const StaffScannerState({
    this.status = StaffScannerStatus.initial,
    this.permissions,
    this.history = const [],
    this.validation,
    this.redeemResult,
    this.payload,
    this.errorMessage,
    this.busy = false,
    this.historyError,
  });

  final StaffScannerStatus status;
  final StaffPermissions? permissions;
  final List<StaffQrScanAudit> history;
  final StaffQrValidation? validation;
  final StaffQrRedeemResult? redeemResult;
  final String? payload;
  final String? errorMessage;
  final bool busy;
  final String? historyError;

  StaffScannerState copyWith({
    StaffScannerStatus? status,
    StaffPermissions? permissions,
    List<StaffQrScanAudit>? history,
    StaffQrValidation? validation,
    StaffQrRedeemResult? redeemResult,
    String? payload,
    String? errorMessage,
    bool? busy,
    String? historyError,
    bool clearError = false,
    bool clearValidation = false,
    bool clearRedeem = false,
    bool clearPayload = false,
    bool clearHistoryError = false,
  }) {
    return StaffScannerState(
      status: status ?? this.status,
      permissions: permissions ?? this.permissions,
      history: history ?? this.history,
      validation: clearValidation ? null : validation ?? this.validation,
      redeemResult: clearRedeem ? null : redeemResult ?? this.redeemResult,
      payload: clearPayload ? null : payload ?? this.payload,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      busy: busy ?? this.busy,
      historyError: clearHistoryError ? null : historyError ?? this.historyError,
    );
  }
}

class StaffScannerBloc extends Bloc<StaffScannerEvent, StaffScannerState> {
  StaffScannerBloc(this._repository, this._auth) : super(const StaffScannerState()) {
    on<StaffScannerPermissionsStarted>(_onPermissions);
    on<StaffScannerHistoryStarted>(_onHistory);
    on<StaffScannerValidate>(_onValidate, transformer: droppable());
    on<StaffScannerRedeem>(_onRedeem, transformer: droppable());
    on<StaffScannerReset>(_onReset);
    on<StaffScannerLogout>((_, _) => _auth.logout());
  }

  final StaffScannerRepository _repository;
  final AuthRepository _auth;

  Future<void> _onPermissions(
    StaffScannerPermissionsStarted event,
    Emitter<StaffScannerState> emit,
  ) async {
    emit(state.copyWith(status: StaffScannerStatus.loading, clearError: true));
    final result = await _repository.permissions();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(
        state.copyWith(status: StaffScannerStatus.ready, permissions: value),
      ),
      failure: (_) => emit(state.copyWith(status: StaffScannerStatus.ready)),
    );
  }

  Future<void> _onHistory(
    StaffScannerHistoryStarted event,
    Emitter<StaffScannerState> emit,
  ) async {
    emit(state.copyWith(status: StaffScannerStatus.loading, clearHistoryError: true));
    final result = await _repository.history();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(
        state.copyWith(status: StaffScannerStatus.ready, history: value),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: StaffScannerStatus.failure,
          historyError: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onValidate(
    StaffScannerValidate event,
    Emitter<StaffScannerState> emit,
  ) async {
    if (state.busy || state.validation != null) return;
    emit(
      state.copyWith(
        busy: true,
        payload: event.payload,
        clearError: true,
        clearRedeem: true,
      ),
    );
    final result = await _repository.validate(payload: event.payload);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(state.copyWith(validation: value, busy: false)),
      failure: (error) => emit(
        state.copyWith(errorMessage: UserErrorMessage.from(error), busy: false),
      ),
    );
  }

  Future<void> _onRedeem(
    StaffScannerRedeem event,
    Emitter<StaffScannerState> emit,
  ) async {
    final payload = state.payload;
    final validation = state.validation;
    if (payload == null || validation == null || state.busy) return;
    emit(state.copyWith(busy: true));
    final result = await _repository.redeem(
      payload: payload,
      qrId: validation.qrId,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(state.copyWith(redeemResult: value, busy: false)),
      failure: (error) => emit(
        state.copyWith(errorMessage: UserErrorMessage.from(error), busy: false),
      ),
    );
  }

  void _onReset(StaffScannerReset event, Emitter<StaffScannerState> emit) {
    emit(
      state.copyWith(
        clearValidation: true,
        clearRedeem: true,
        clearPayload: true,
        clearError: true,
        busy: false,
      ),
    );
  }
}
