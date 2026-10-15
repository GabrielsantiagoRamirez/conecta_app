import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import 'courier_delivery_event.dart';
import 'courier_delivery_state.dart';

export 'courier_delivery_event.dart';
export 'courier_delivery_state.dart';

class CourierDeliveryBloc
    extends Bloc<CourierDeliveryEvent, CourierDeliveryState> {
  CourierDeliveryBloc(
    this._repository, {
    required LocationService locationService,
  }) : _locationService = locationService,
       super(const CourierDeliveryState()) {
    on<CourierAvailableOrdersStarted>(_onAvailable, transformer: restartable());
    on<CourierOrdersStarted>(_onOrders, transformer: restartable());
    on<CourierOrderDetailStarted>(_onDetail, transformer: restartable());
    on<CourierOrderClaimRequested>(_onClaim, transformer: droppable());
    on<CourierOrderActionRequested>(_onAction, transformer: droppable());
  }

  final DeliveryRepository _repository;
  final LocationService _locationService;
  Timer? _locationTimer;
  int _noticeNonce = 0;

  @override
  Future<void> close() {
    _locationTimer?.cancel();
    return super.close();
  }

  Future<void> _onAvailable(
    CourierAvailableOrdersStarted event,
    Emitter<CourierDeliveryState> emit,
  ) async {
    try {
      emit(
        state.copyWith(status: CourierDeliveryStatus.loading, clearError: true),
      );
      final lat = state.courierLat;
      final lng = state.courierLng;
      final previousProfile = state.profile;
      await _resolveCourierLocation(emit, previousProfile);
      if (isClosed || emit.isDone) return;
      final profileResult = await _repository.me();
      if (isClosed || emit.isDone) return;
      final result = await _repository.availableOrders();
      if (isClosed || emit.isDone) return;
      DeliveryProfile? profile;
      profileResult.when(
        success: (value) => profile = value,
        failure: (_) => profile = null,
      );
      result.when(
        success: (orders) => emit(
          state.copyWith(
            status: CourierDeliveryStatus.loaded,
            availableOrders: orders,
            profile: profile,
            clearProfile: profile == null,
            clearError: true,
            courierLat: state.courierLat ?? lat,
            courierLng: state.courierLng ?? lng,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: CourierDeliveryStatus.failure,
            errorMessage: UserErrorMessage.from(error),
            profile: profile,
            clearProfile: profile == null,
          ),
        ),
      );
    } finally {
      _complete(event.completer);
    }
  }

  Future<void> _resolveCourierLocation(
    Emitter<CourierDeliveryState> emit,
    DeliveryProfile? previousProfile,
  ) async {
    try {
      final location = await _locationService.currentLocation();
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          courierLat: location.latitude,
          courierLng: location.longitude,
        ),
      );
    } catch (_) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          courierLat: state.courierLat ?? previousProfile?.lastLatitude,
          courierLng: state.courierLng ?? previousProfile?.lastLongitude,
        ),
      );
    }
  }

  Future<void> _onOrders(
    CourierOrdersStarted event,
    Emitter<CourierDeliveryState> emit,
  ) async {
    try {
      emit(
        state.copyWith(status: CourierDeliveryStatus.loading, clearError: true),
      );
      final result = await _repository.orders();
      if (isClosed || emit.isDone) return;
      result.when(
        success: (items) => emit(
          state.copyWith(
            status: CourierDeliveryStatus.loaded,
            orders: items,
            clearError: true,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: CourierDeliveryStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      _complete(event.completer);
    }
  }

  Future<void> _onDetail(
    CourierOrderDetailStarted event,
    Emitter<CourierDeliveryState> emit,
  ) async {
    _locationTimer?.cancel();
    final result = await _repository.order(event.orderId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (order) {
        emit(
          state.copyWith(
            status: CourierDeliveryStatus.loaded,
            order: order,
            clearError: true,
          ),
        );
        _configureLocationBroadcast();
      },
      failure: (error) => emit(
        state.copyWith(
          status: CourierDeliveryStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _configureLocationBroadcast() {
    _locationTimer?.cancel();
    final order = state.order;
    if (order == null) return;
    final status = order.status.toLowerCase();
    final active =
        status.contains('accepted') ||
        status.contains('picked') ||
        status.contains('way') ||
        status.contains('arrived');
    if (!active) return;
    unawaited(_broadcastLocation());
    _locationTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(_broadcastLocation());
    });
  }

  Future<void> _broadcastLocation() async {
    final order = state.order;
    if (order == null || isClosed) return;
    try {
      final location = await _locationService.currentLocation();
      if (isClosed) return;
      await _repository.updateLocation(
        location.latitude,
        location.longitude,
        location.accuracy,
      );
      if (isClosed) return;
      await _repository.postTracking(
        orderId: order.id,
        latitude: location.latitude,
        longitude: location.longitude,
        status: order.status,
      );
    } catch (_) {}
  }

  Future<void> _onClaim(
    CourierOrderClaimRequested event,
    Emitter<CourierDeliveryState> emit,
  ) async {
    emit(state.copyWith(claimingId: event.orderId));
    final result = await _repository.claimOrder(event.orderId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (claimed) => emit(
        state.copyWith(
          clearClaiming: true,
          notice: CourierDeliveryNotice(
            nonce: ++_noticeNonce,
            claimedOrderId: claimed.id,
          ),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          clearClaiming: true,
          notice: CourierDeliveryNotice(
            nonce: ++_noticeNonce,
            message: UserErrorMessage.from(error),
          ),
        ),
      ),
    );
  }

  Future<void> _onAction(
    CourierOrderActionRequested event,
    Emitter<CourierDeliveryState> emit,
  ) async {
    emit(state.copyWith(acting: true));
    final result = await _repository.action(
      event.orderId,
      event.action,
      pin: event.pin,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (order) {
        emit(state.copyWith(order: order, acting: false));
        _configureLocationBroadcast();
      },
      failure: (error) => emit(
        state.copyWith(
          acting: false,
          notice: CourierDeliveryNotice(
            nonce: ++_noticeNonce,
            message: UserErrorMessage.from(error),
          ),
        ),
      ),
    );
  }

  void _complete(Completer<void>? completer) {
    if (completer != null && !completer.isCompleted) completer.complete();
  }
}
