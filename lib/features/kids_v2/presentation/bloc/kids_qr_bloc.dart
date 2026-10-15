import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/device/device_installation_service.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/permissions/app_permission_service.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../data/realtime/kids_realtime_controller.dart';
import '../../data/repositories/kids_v2_repositories.dart';
import '../../domain/models/kids_v2_models.dart';
import '../controllers/kids_shield_controller.dart';

sealed class KidsQrEvent {
  const KidsQrEvent();
}

final class KidsQrStarted extends KidsQrEvent {
  const KidsQrStarted();
}

final class KidsQrRequestCamera extends KidsQrEvent {
  const KidsQrRequestCamera();
}

final class KidsQrScan extends KidsQrEvent {
  const KidsQrScan({required this.merchantQr, required this.amount});

  final String merchantQr;
  final double amount;
}

final class KidsQrConfirm extends KidsQrEvent {
  const KidsQrConfirm();
}

final class KidsQrRefresh extends KidsQrEvent {
  const KidsQrRefresh();
}

final class KidsQrReset extends KidsQrEvent {
  const KidsQrReset();
}

final class KidsQrResume extends KidsQrEvent {
  const KidsQrResume();
}

final class KidsQrPause extends KidsQrEvent {
  const KidsQrPause();
}

final class KidsQrClearOffer extends KidsQrEvent {
  const KidsQrClearOffer();
}

final class KidsQrRealtimeChanged extends KidsQrEvent {
  const KidsQrRealtimeChanged(this.realtime);

  final KidsRealtimeState realtime;
}

class KidsQrState {
  const KidsQrState({
    this.deviceReady = false,
    this.cameraReady = false,
    this.deviceId = '',
    this.loading = false,
    this.refreshingProgress = false,
    this.session,
    this.shield,
    this.tracking,
    this.approval,
    this.errorMessage,
    this.confirmKey,
    this.realtime = const KidsRealtimeState(
      phase: KidsRealtimePhase.stopped,
      cursor: 0,
    ),
    this.offerTutor = false,
    this.restartCameraSeq = 0,
    this.noticeSeq = 0,
  });

  final bool deviceReady;
  final bool cameraReady;
  final String deviceId;
  final bool loading;
  final bool refreshingProgress;
  final KidsQrScanResponse? session;
  final KidsShieldState? shield;
  final KidsPaymentStatusSnapshot? tracking;
  final KidsPaymentStatusSnapshot? approval;
  final String? errorMessage;
  final String? confirmKey;
  final KidsRealtimeState realtime;
  final bool offerTutor;
  final int restartCameraSeq;
  final int noticeSeq;

  bool get approvalGranted {
    final current = approval;
    if (current == null) return false;
    final label = current.statusLabel.toLowerCase();
    return current.approved == true ||
        label.contains('approved') ||
        label.contains('aprob');
  }

  bool get canConfirm {
    final current = shield;
    if (current == null || current.rejected) return false;
    if (current.decision.requiresApproval) return approvalGranted;
    return current.decision.allowed;
  }

  KidsQrState copyWith({
    bool? deviceReady,
    bool? cameraReady,
    String? deviceId,
    bool? loading,
    bool? refreshingProgress,
    KidsQrScanResponse? session,
    KidsShieldState? shield,
    KidsPaymentStatusSnapshot? tracking,
    KidsPaymentStatusSnapshot? approval,
    String? errorMessage,
    String? confirmKey,
    KidsRealtimeState? realtime,
    bool? offerTutor,
    int? restartCameraSeq,
    int? noticeSeq,
    bool clearSession = false,
    bool clearError = false,
    bool clearShield = false,
    bool clearTracking = false,
    bool clearApproval = false,
    bool clearConfirmKey = false,
  }) {
    return KidsQrState(
      deviceReady: deviceReady ?? this.deviceReady,
      cameraReady: cameraReady ?? this.cameraReady,
      deviceId: deviceId ?? this.deviceId,
      loading: loading ?? this.loading,
      refreshingProgress: refreshingProgress ?? this.refreshingProgress,
      session: clearSession ? null : session ?? this.session,
      shield: clearShield ? null : shield ?? this.shield,
      tracking: clearTracking ? null : tracking ?? this.tracking,
      approval: clearApproval ? null : approval ?? this.approval,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      confirmKey: clearConfirmKey ? null : confirmKey ?? this.confirmKey,
      realtime: realtime ?? this.realtime,
      offerTutor: offerTutor ?? this.offerTutor,
      restartCameraSeq: restartCameraSeq ?? this.restartCameraSeq,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class KidsQrBloc extends Bloc<KidsQrEvent, KidsQrState> {
  KidsQrBloc({
    required KidsRepository repository,
    required KidsRealtimeRepository realtime,
    required DeviceInstallationService installation,
    required int kidId,
    KidsRealtimeCursorStore? cursorStore,
  }) : _repository = repository,
       _installation = installation,
       _kidId = kidId,
       _realtime = KidsRealtimeController(
         repository: realtime,
         cursorStore:
            cursorStore ??
            SecureStorageKidsRealtimeCursorStore(getIt<SecureStorage>()),
       ),
       super(const KidsQrState()) {
    on<KidsQrStarted>(_onStarted);
    on<KidsQrRequestCamera>(_onRequestCamera, transformer: droppable());
    on<KidsQrScan>(_onScan, transformer: droppable());
    on<KidsQrConfirm>(_onConfirm, transformer: droppable());
    on<KidsQrRefresh>(_onRefresh);
    on<KidsQrReset>(_onReset);
    on<KidsQrResume>((_, _) => _realtime.resume());
    on<KidsQrPause>((_, _) => _realtime.pause());
    on<KidsQrClearOffer>((_, emit) => emit(state.copyWith(offerTutor: false)));
    on<KidsQrRealtimeChanged>(
      (event, emit) => emit(state.copyWith(realtime: event.realtime)),
    );
  }

  final KidsRepository _repository;
  final DeviceInstallationService _installation;
  final int _kidId;
  final KidsRealtimeController _realtime;
  StreamSubscription<KidsRealtimeState>? _states;
  StreamSubscription<KidsRealtimeEvent>? _events;

  @override
  Future<void> close() async {
    await _states?.cancel();
    await _events?.cancel();
    await _realtime.dispose();
    return super.close();
  }

  Future<void> _onStarted(
    KidsQrStarted event,
    Emitter<KidsQrState> emit,
  ) async {
    final deviceId = await _installation.deviceId();
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(deviceReady: true, deviceId: deviceId));
    _states = _realtime.states.listen((value) {
      if (!isClosed) add(KidsQrRealtimeChanged(value));
    });
    _events = _realtime.events.listen((_) {
      if (!isClosed) add(const KidsQrRefresh());
    });
  }

  Future<void> _onRequestCamera(
    KidsQrRequestCamera event,
    Emitter<KidsQrState> emit,
  ) async {
    final granted = await getIt<AppPermissionService>().requestCameraIfNeeded();
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(cameraReady: granted));
  }

  Future<void> _onScan(KidsQrScan event, Emitter<KidsQrState> emit) async {
    if (state.deviceId.isEmpty) return;
    emit(
      state.copyWith(
        loading: true,
        clearError: true,
        clearShield: true,
        clearTracking: true,
        clearApproval: true,
      ),
    );
    final permissionGranted = await getIt<AppPermissionService>()
        .requestLocationIfNeeded();
    if (isClosed || emit.isDone) return;
    if (!permissionGranted) {
      _fail(
        emit,
        'La ubicación es obligatoria para validar geocercas de forma segura.',
      );
      return;
    }
    late final dynamic location;
    try {
      location = await getIt<LocationService>().currentLocation();
    } catch (error) {
      if (isClosed || emit.isDone) return;
      _fail(emit, UserErrorMessage.from(error));
      return;
    }
    final result = await _repository.scanQr(
      KidsQrScanRequest(
        kidId: _kidId,
        deviceId: state.deviceId,
        merchantQr: normalizeKidsMerchantQr(event.merchantQr),
        amount: event.amount,
        latitude: location.latitude,
        longitude: location.longitude,
      ),
    );
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (value) async {
        final key =
            'kids-qr-${state.deviceId}-${DateTime.now().microsecondsSinceEpoch}';
        emit(state.copyWith(session: value, confirmKey: key));
        final shieldResult = await KidsShieldController(
          _repository,
        ).validate(value.paymentSessionId);
        if (isClosed || emit.isDone) return;
        await shieldResult.when(
          success: (shield) async {
            emit(
              state.copyWith(
                shield: shield,
                loading: false,
                errorMessage: shield.message,
                clearError: shield.message == null,
                noticeSeq: state.noticeSeq + 1,
              ),
            );
            await _refresh(emit);
            if (isClosed || emit.isDone) return;
            if (!shield.rejected &&
                !(state.tracking?.terminal == true ||
                    state.approval?.terminal == true)) {
              await _realtime.start(value.paymentSessionId);
            }
          },
          failure: (error) async {
            emit(
              state.copyWith(
                loading: false,
                errorMessage: UserErrorMessage.from(error),
                noticeSeq: state.noticeSeq + 1,
              ),
            );
          },
        );
      },
      failure: (error) async => _fail(emit, UserErrorMessage.from(error)),
    );
  }

  Future<void> _onConfirm(
    KidsQrConfirm event,
    Emitter<KidsQrState> emit,
  ) async {
    final session = state.session;
    final key = state.confirmKey;
    if (session == null || key == null || !state.canConfirm) return;
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _repository.confirmQr(
      KidsQrConfirmRequest(
        paymentSessionId: session.paymentSessionId,
        idempotencyKey: key,
      ),
    );
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (value) async {
        final statusKey = value.statusKey.toUpperCase();
        final waitingTutor =
            statusKey.contains('WAIT') ||
            statusKey.contains('PARENT') ||
            statusKey.contains('PENDING');
        emit(
          state.copyWith(
            loading: false,
            offerTutor: waitingTutor,
            errorMessage: waitingTutor
                ? 'Saldo insuficiente. Pedimos el pago a tu tutor. No se usa tarjeta de respaldo.'
                : 'Pago enviado. Estado: ${value.statusKey.isEmpty ? value.status : value.statusKey}',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
        await _refresh(emit);
      },
      failure: (error) async {
        final code = error is AppException ? error.code?.toUpperCase() : null;
        final text = UserErrorMessage.from(error).toLowerCase();
        final offer =
            code == 'INSUFFICIENT_FUNDS' ||
            code == 'INSUFFICIENT_BALANCE' ||
            text.contains('saldo insuficiente');
        emit(
          state.copyWith(
            loading: false,
            offerTutor: offer,
            errorMessage: UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
    );
  }

  Future<void> _onRefresh(
    KidsQrRefresh event,
    Emitter<KidsQrState> emit,
  ) => _refresh(emit);

  Future<void> _refresh(Emitter<KidsQrState> emit) async {
    final session = state.session;
    if (session == null || state.refreshingProgress) return;
    emit(state.copyWith(refreshingProgress: true));
    final tracking = await _repository.tracking(session.paymentSessionId);
    final approval =
        session.approvalRequired || state.shield?.decision.requiresApproval == true
        ? await _repository.approval(session.paymentSessionId)
        : null;
    if (isClosed || emit.isDone) return;
    KidsPaymentStatusSnapshot? trackingValue = state.tracking;
    KidsPaymentStatusSnapshot? approvalValue = state.approval;
    var error = state.errorMessage;
    tracking.when(
      success: (value) => trackingValue = value,
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    approval?.when(
      success: (value) => approvalValue = value,
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    emit(
      state.copyWith(
        refreshingProgress: false,
        tracking: trackingValue,
        approval: approvalValue,
        errorMessage: error,
      ),
    );
    if (trackingValue?.terminal == true || approvalValue?.terminal == true) {
      await _realtime.stop();
    }
  }

  Future<void> _onReset(KidsQrReset event, Emitter<KidsQrState> emit) async {
    await _realtime.stop();
    if (isClosed || emit.isDone) return;
    emit(
      state.copyWith(
        clearSession: true,
        clearShield: true,
        clearTracking: true,
        clearApproval: true,
        clearError: true,
        clearConfirmKey: true,
        offerTutor: false,
        restartCameraSeq: state.restartCameraSeq + 1,
      ),
    );
  }

  void _fail(Emitter<KidsQrState> emit, String message) {
    emit(
      state.copyWith(
        loading: false,
        errorMessage: message,
        restartCameraSeq: state.restartCameraSeq + 1,
        noticeSeq: state.noticeSeq + 1,
      ),
    );
  }
}

String normalizeKidsMerchantQr(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return value;
  final upper = value.toUpperCase();
  if (upper.startsWith('CIERVO://') ||
      upper.startsWith('CIERVO-QR-') ||
      upper.startsWith('CIERVO-MERCHANT-')) {
    return value;
  }
  final cv = RegExp(r'^CV0*(\d+)$', caseSensitive: false).firstMatch(value);
  if (cv != null) {
    return 'CIERVO-MERCHANT-${cv.group(1)}';
  }
  if (RegExp(r'^\d+$').hasMatch(value)) {
    return 'CIERVO-MERCHANT-$value';
  }
  return value;
}
