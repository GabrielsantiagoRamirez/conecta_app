import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/kids/selected_kid_context.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../data/durable_pin_service.dart';
import '../../domain/entities/ciervo_pin.dart';
import '../../domain/repositories/pins_repository.dart';
import 'pins_event.dart';
import 'pins_state.dart';

export 'pins_event.dart';
export 'pins_state.dart';

class PinsBloc extends Bloc<PinsEvent, PinsState> {
  PinsBloc(
    this._repository, {
    required DurablePinService durable,
    required ProfileRepository profile,
    required KidsRepository kids,
    required SelectedKidContext selectedKid,
  }) : _durable = durable,
       _profile = profile,
       _kids = kids,
       _selectedKid = selectedKid,
       super(const PinsState()) {
    on<PinsLoadRequested>(_onLoad);
    on<PinsRefreshDurableRequested>(_onRefreshDurable);
    on<PinsCreatePaymentRequested>(_onCreate);
    on<PinsCancelRequested>(_onCancel);
    on<PinsHelpStatusRequested>(_onHelpStatus);
    on<PinsHelpSeen>(_onHelpSeen);
  }

  final PinsRepository _repository;
  final DurablePinService _durable;
  final ProfileRepository _profile;
  final KidsRepository _kids;
  final SelectedKidContext _selectedKid;
  String? _ownerUserId;

  Future<void> run(PinsEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<T> runFor<T>(PinsEvent event) async {
    add(event);
    final value = await event.completer.future;
    return value as T;
  }

  Future<void> _onLoad(
    PinsLoadRequested event,
    Emitter<PinsState> emit,
  ) async {
    emit(
      state.copyWith(status: PinsStatus.loading, clearError: true),
    );
    final profileResult = await _profile.getMe();
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    final ownerId = profileResult.when(
      success: (profile) => profile.id,
      failure: (_) => '',
    );
    _ownerUserId = ownerId;

    var durable = state.durablePin;
    String? error;
    if (ownerId.isNotEmpty) {
      final durableResult = await _durable.ensureActive(
        ownerUserId: ownerId,
        walletCardId: event.walletCardId,
        currency: event.currency,
      );
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      durableResult.when(
        success: (pin) => durable = pin,
        failure: (failure) => error = UserErrorMessage.from(failure),
      );
    }

    final result = await _repository.myPins();
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    var pins = state.pins;
    result.when(
      success: (items) => pins = items,
      failure: (failure) => error ??= UserErrorMessage.from(failure),
    );
    emit(
      state.copyWith(
        status: PinsStatus.ready,
        pins: pins,
        durablePin: durable,
        errorMessage: error,
        clearError: error == null,
        clearDurable: durable == null && ownerId.isEmpty,
      ),
    );
    _finish(event, durable);
  }

  Future<void> _onRefreshDurable(
    PinsRefreshDurableRequested event,
    Emitter<PinsState> emit,
  ) async {
    final ownerId = _ownerUserId;
    if (ownerId == null || ownerId.isEmpty || state.rotating) {
      _finish(event, null);
      return;
    }
    emit(state.copyWith(rotating: true, clearError: true));
    final result = await _durable.ensureActive(
      ownerUserId: ownerId,
      walletCardId: event.walletCardId,
      currency: event.currency,
      forceRefresh: event.forceRefresh,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (pin) => emit(
        state.copyWith(durablePin: pin, rotating: false, clearError: true),
      ),
      failure: (error) => emit(
        state.copyWith(
          rotating: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PinsEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, null);
  }

  Future<void> _onCreate(
    PinsCreatePaymentRequested event,
    Emitter<PinsState> emit,
  ) async {
    final kidId = _selectedKid.kidId;
    String? childWalletCardId;
    if (kidId != null) {
      final cards = await _kids.childWalletCards(kidId);
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      cards.when(
        success: (items) {
          for (final item in items) {
            if (item is Map) {
              final map = Map<String, dynamic>.from(item);
              final isPrimary = map['isPrimary'] == true;
              final id = '${map['id'] ?? map['cardId'] ?? ''}';
              if (id.isNotEmpty && (isPrimary || childWalletCardId == null)) {
                childWalletCardId = id;
                if (isPrimary) break;
              }
            }
          }
        },
        failure: (_) {},
      );
      if (childWalletCardId == null) {
        emit(
          state.copyWith(
            errorMessage: 'El menor no tiene tarjeta wallet disponible.',
            effect: PinsEffect.failed,
            effectSerial: state.effectSerial + 1,
          ),
        );
        _finish(event, null);
        return;
      }
    }

    final result = await _repository.createPin(
      walletCardId: event.walletCardId,
      businessId: event.businessId,
      amount: event.amount,
      currency: event.currency,
      kidsMode: kidId != null,
      childProfileId: kidId,
      childWalletCardId: childWalletCardId,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    CiervoPin? created;
    await result.when(
      success: (pin) async {
        created = pin;
        emit(
          state.copyWith(
            effect: PinsEffect.created,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
        await _reloadPins(emit);
      },
      failure: (error) async {
        emit(
          state.copyWith(
            errorMessage: UserErrorMessage.from(error),
            effect: PinsEffect.failed,
            effectSerial: state.effectSerial + 1,
          ),
        );
      },
    );
    _finish(event, created);
  }

  Future<void> _onCancel(
    PinsCancelRequested event,
    Emitter<PinsState> emit,
  ) async {
    final result = await _repository.cancelPin(event.pin.id);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    var ok = false;
    result.when(
      success: (_) => ok = true,
      failure: (error) => emit(
        state.copyWith(
          errorMessage: UserErrorMessage.from(error),
          effect: PinsEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    if (ok) {
      emit(
        state.copyWith(
          effect: PinsEffect.cancelled,
          effectSerial: state.effectSerial + 1,
          clearError: true,
        ),
      );
      if (!isClosed && !emit.isDone) {
        await _reloadPins(emit);
      }
    }
    _finish(event, ok);
  }

  Future<void> _reloadPins(Emitter<PinsState> emit) async {
    final result = await _repository.myPins();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(state.copyWith(pins: items, status: PinsStatus.ready)),
      failure: (error) => emit(
        state.copyWith(errorMessage: UserErrorMessage.from(error)),
      ),
    );
  }

  Future<void> _onHelpStatus(
    PinsHelpStatusRequested event,
    Emitter<PinsState> emit,
  ) async {
    final seen = await _durable.hasSeenHelp();
    if (isClosed || emit.isDone) {
      _finish(event, true);
      return;
    }
    _finish(event, seen);
  }

  Future<void> _onHelpSeen(
    PinsHelpSeen event,
    Emitter<PinsState> emit,
  ) async {
    await _durable.markHelpSeen();
    _finish(event, null);
  }

  void _finish(PinsEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}
