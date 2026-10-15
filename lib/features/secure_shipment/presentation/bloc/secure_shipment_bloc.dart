import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../data/secure_shipment_repository.dart';
import '../../domain/models/secure_shipment.dart';
import 'secure_shipment_event.dart';
import 'secure_shipment_state.dart';

export 'secure_shipment_event.dart';
export 'secure_shipment_state.dart';

class SecureShipmentBloc
    extends Bloc<SecureShipmentEvent, SecureShipmentState> {
  SecureShipmentBloc(
    this._repository, {
    required ProfileRepository profile,
    required WalletRepository wallet,
  }) : _profile = profile,
       _wallet = wallet,
       super(const SecureShipmentState()) {
    on<SecureShipmentListsRequested>(_onLists);
    on<SecureShipmentReceiverPicked>(_onReceiver);
    on<SecureShipmentCreateRequested>(_onCreate, transformer: droppable());
    on<SecureShipmentOpened>(_onOpened);
    on<SecureShipmentAcceptRequested>(_onAccept);
    on<SecureShipmentRejectRequested>(_onReject);
    on<SecureShipmentCancelRequested>(_onCancel);
    on<SecureShipmentCardsRequested>(_onCards);
    on<SecureShipmentHoldRequested>(_onHold);
    on<SecureShipmentGeneratePinsRequested>(_onGeneratePins);
    on<SecureShipmentValidatePinRequested>(_onValidatePin);
    on<SecureShipmentSynchronizeRequested>(_onSync);
    on<SecureShipmentExecutePaymentRequested>(
      _onPay,
      transformer: droppable(),
    );
    on<SecureShipmentReceiptRequested>(_onReceipt);
    on<SecureShipmentDisputeRequested>(_onDispute);
    on<SecureShipmentNotice>(_onNotice);
  }

  final SecureShipmentRepository _repository;
  final ProfileRepository _profile;
  final WalletRepository _wallet;

  Future<void> run(SecureShipmentEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<T> runFor<T>(SecureShipmentEvent event) async {
    add(event);
    final value = await event.completer.future;
    return value as T;
  }

  Future<void> _onLists(
    SecureShipmentListsRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    emit(
      state.copyWith(
        status: SecureShipmentStatus.loading,
        clearError: true,
      ),
    );
    final sentResult = await _repository.listShipments(sentOnly: true);
    if (_closed(event, emit)) return;
    final receivedResult = await _repository.listShipments(receivedOnly: true);
    if (_closed(event, emit)) return;
    final reportResult = await _repository.userReport();
    if (_closed(event, emit)) return;

    var sent = state.sent;
    var received = state.received;
    var report = state.report;
    String? error;
    sentResult.when(
      success: (items) => sent = items,
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    receivedResult.when(
      success: (items) => received = items,
      failure: (failure) => error ??= UserErrorMessage.from(failure),
    );
    reportResult.when(success: (value) => report = value, failure: (_) {});
    emit(
      state.copyWith(
        status: error == null && sent.isEmpty && received.isEmpty
            ? SecureShipmentStatus.ready
            : error != null && sent.isEmpty && received.isEmpty
            ? SecureShipmentStatus.failure
            : SecureShipmentStatus.ready,
        sent: sent,
        received: received,
        report: report,
        errorMessage: error,
        clearError: error == null,
      ),
    );
    _finish(event, null);
  }

  void _onReceiver(
    SecureShipmentReceiverPicked event,
    Emitter<SecureShipmentState> emit,
  ) {
    emit(
      state.copyWith(
        receiverUserId: event.userId,
        receiverName: event.name,
        clearError: true,
      ),
    );
    _finish(event, null);
  }

  void _onNotice(
    SecureShipmentNotice event,
    Emitter<SecureShipmentState> emit,
  ) {
    emit(
      state.effectOf(
        SecureShipmentEffect.failed,
        errorMessage: event.message,
        busy: false,
      ),
    );
    _finish(event, null);
  }

  Future<void> _onCreate(
    SecureShipmentCreateRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    if (event.originAddress.trim().isEmpty ||
        event.destinationAddress.trim().isEmpty ||
        event.totalAmount == null) {
      emit(
        state.effectOf(
          SecureShipmentEffect.failed,
          errorMessage: 'Completa origen, destino y monto total.',
        ),
      );
      _finish(event, null);
      return;
    }
    if (event.receiverUserId == null) {
      emit(
        state.effectOf(
          SecureShipmentEffect.failed,
          errorMessage: 'Selecciona quién recibirá el envío.',
        ),
      );
      _finish(event, null);
      return;
    }
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.createShipment(
      originAddress: event.originAddress,
      destinationAddress: event.destinationAddress,
      totalAmount: event.totalAmount!,
      receiverUserId: event.receiverUserId,
      receiverName: event.receiverName,
      productValue: event.productValue,
      shippingValue: event.shippingValue,
      insuranceValue: event.insuranceValue,
      taxValue: event.taxValue,
      commissionValue: event.commissionValue,
      logisticsCompany: event.logisticsCompany,
      trackingNumber: event.trackingNumber,
      observations: event.observations,
    );
    if (_closed(event, emit)) return;
    result.when(
      success: (shipment) => emit(
        state.effectOf(
          SecureShipmentEffect.created,
          shipment: shipment,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.effectOf(
          SecureShipmentEffect.failed,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
    _finish(event, state.shipment);
  }

  Future<void> _onOpened(
    SecureShipmentOpened event,
    Emitter<SecureShipmentState> emit,
  ) async {
    if (state.currentUserId == null) {
      final profile = await _profile.getMe();
      if (_closed(event, emit)) return;
      profile.when(
        success: (value) =>
            emit(state.copyWith(currentUserId: value.id)),
        failure: (_) {},
      );
    }
    await _load(event.publicId, emit);
    _finish(event, state.shipment);
  }

  Future<void> _onAccept(
    SecureShipmentAcceptRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    await _mutate(
      event,
      emit,
      effect: SecureShipmentEffect.accepted,
      successMessage: 'Envío aceptado.',
      action: () => _repository.acceptShipment(event.publicId),
      publicId: event.publicId,
    );
  }

  Future<void> _onReject(
    SecureShipmentRejectRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    await _mutate(
      event,
      emit,
      effect: SecureShipmentEffect.rejected,
      successMessage: 'Envío rechazado.',
      action: () => _repository.rejectShipment(event.publicId),
      publicId: event.publicId,
    );
  }

  Future<void> _onCancel(
    SecureShipmentCancelRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    await _mutate(
      event,
      emit,
      effect: SecureShipmentEffect.cancelled,
      successMessage: 'Envío cancelado.',
      action: () => _repository.cancelShipment(event.publicId),
      publicId: event.publicId,
    );
  }

  Future<void> _onCards(
    SecureShipmentCardsRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    final cardsResult = await _wallet.cards();
    if (_closed(event, emit)) return;
    final cards = cardsResult.when(
      success: (value) => value,
      failure: (_) => <WalletCard>[],
    );
    _finish(event, cards);
  }

  Future<void> _onHold(
    SecureShipmentHoldRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true, clearRecharge: true));
    final result = await _repository.createHold(
      publicId: event.publicId,
      walletCardId: event.card.id,
    );
    if (_closed(event, emit)) return;
    await result.when(
      success: (_) async {
        emit(
          state.effectOf(
            SecureShipmentEffect.held,
            successMessage: 'Fondos retenidos correctamente.',
            clearRecharge: true,
          ),
        );
        await _load(event.publicId, emit);
      },
      failure: (error) async {
        final msg = UserErrorMessage.from(error).toLowerCase();
        if (msg.contains('saldo') || msg.contains('insufficient')) {
          emit(
            state.effectOf(
              SecureShipmentEffect.insufficient,
              rechargeCard: event.card,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
        } else {
          emit(
            state.effectOf(
              SecureShipmentEffect.failed,
              errorMessage: UserErrorMessage.from(error),
              clearRecharge: true,
            ),
          );
        }
      },
    );
    _finish(event, null);
  }

  Future<void> _onGeneratePins(
    SecureShipmentGeneratePinsRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.generatePins(publicId: event.publicId);
    if (_closed(event, emit)) return;
    SecureShipmentPinResult? pins;
    await result.when(
      success: (value) async {
        pins = value;
        emit(state.effectOf(SecureShipmentEffect.pins, clearError: true));
        await _load(event.publicId, emit);
      },
      failure: (error) async {
        emit(
          state.effectOf(
            SecureShipmentEffect.failed,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
    _finish(event, pins);
  }

  Future<void> _onValidatePin(
    SecureShipmentValidatePinRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    if (state.pinBlockedUntil != null &&
        DateTime.now().isBefore(state.pinBlockedUntil!)) {
      emit(
        state.effectOf(
          SecureShipmentEffect.failed,
          errorMessage: 'PIN bloqueado temporalmente. Intenta más tarde.',
        ),
      );
      _finish(event, false);
      return;
    }
    if (event.pin.trim().length < 4) {
      emit(
        state.effectOf(
          SecureShipmentEffect.failed,
          errorMessage: 'Ingresa tu PIN de entrega.',
        ),
      );
      _finish(event, false);
      return;
    }
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.validatePin(
      publicId: event.publicId,
      pin: event.pin,
      role: event.role,
    );
    if (_closed(event, emit)) return;
    var ok = false;
    await result.when(
      success: (_) async {
        ok = true;
        emit(
          state.effectOf(
            SecureShipmentEffect.validated,
            successMessage: 'PIN validado.',
            clearError: true,
          ),
        );
        await _load(event.publicId, emit);
      },
      failure: (error) async {
        final msg = UserErrorMessage.from(error).toLowerCase();
        emit(
          state.effectOf(
            SecureShipmentEffect.failed,
            errorMessage: UserErrorMessage.from(error),
            pinBlockedUntil: msg.contains('bloque') || msg.contains('15')
                ? DateTime.now().add(const Duration(minutes: 15))
                : null,
          ),
        );
      },
    );
    _finish(event, ok);
  }

  Future<void> _onSync(
    SecureShipmentSynchronizeRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    await _mutate(
      event,
      emit,
      effect: SecureShipmentEffect.synced,
      successMessage: 'Entrega confirmada.',
      action: () => _repository.synchronizePins(publicId: event.publicId),
      publicId: event.publicId,
    );
  }

  Future<void> _onPay(
    SecureShipmentExecutePaymentRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.executePayment(publicId: event.publicId);
    if (_closed(event, emit)) return;
    Map<String, dynamic>? receipt;
    await result.when(
      success: (_) async {
        final receiptResult = await _repository.getReceipt(event.publicId);
        if (isClosed || emit.isDone) return;
        receiptResult.when(
          success: (data) => receipt = data,
          failure: (error) => emit(
            state.effectOf(
              SecureShipmentEffect.failed,
              errorMessage: UserErrorMessage.from(error),
            ),
          ),
        );
        if (receipt != null) {
          emit(
            state.effectOf(
              SecureShipmentEffect.paid,
              receipt: receipt,
              clearError: true,
            ),
          );
        }
        await _load(event.publicId, emit);
      },
      failure: (error) async {
        emit(
          state.effectOf(
            SecureShipmentEffect.failed,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
    _finish(event, receipt);
  }

  Future<void> _onReceipt(
    SecureShipmentReceiptRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.getReceipt(event.publicId);
    if (_closed(event, emit)) return;
    Map<String, dynamic>? receipt;
    result.when(
      success: (data) {
        receipt = data;
        emit(
          state.effectOf(
            SecureShipmentEffect.receipt,
            receipt: data,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.effectOf(
          SecureShipmentEffect.failed,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
    _finish(event, receipt);
  }

  Future<void> _onDispute(
    SecureShipmentDisputeRequested event,
    Emitter<SecureShipmentState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.openDispute(
      publicId: event.publicId,
      reason: event.reason,
    );
    if (_closed(event, emit)) return;
    await result.when(
      success: (_) async {
        emit(
          state.effectOf(
            SecureShipmentEffect.disputed,
            successMessage: 'Disputa registrada. Fondos congelados.',
            clearError: true,
          ),
        );
        await _load(event.publicId, emit);
      },
      failure: (error) async {
        emit(
          state.effectOf(
            SecureShipmentEffect.failed,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
    _finish(event, null);
  }

  Future<void> _mutate(
    SecureShipmentEvent event,
    Emitter<SecureShipmentState> emit, {
    required SecureShipmentEffect effect,
    required String successMessage,
    required Future<Result<SecureShipment>> Function() action,
    required String publicId,
  }) async {
    if (state.busy) {
      _finish(event, null);
      return;
    }
    emit(state.copyWith(busy: true, clearError: true));
    final result = await action();
    if (_closed(event, emit)) return;
    await result.when(
      success: (_) async {
        emit(
          state.effectOf(
            effect,
            successMessage: successMessage,
            clearError: true,
          ),
        );
        await _load(publicId, emit);
      },
      failure: (error) async {
        emit(
          state.effectOf(
            SecureShipmentEffect.failed,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
    _finish(event, null);
  }

  Future<void> _load(String publicId, Emitter<SecureShipmentState> emit) async {
    if (state.shipment == null) {
      emit(
        state.copyWith(status: SecureShipmentStatus.loading, clearError: true),
      );
    }
    final result = await _repository.getShipment(publicId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (shipment) => emit(
        state.copyWith(
          status: SecureShipmentStatus.ready,
          shipment: shipment,
          busy: false,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: SecureShipmentStatus.failure,
          busy: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  bool _closed(SecureShipmentEvent event, Emitter<SecureShipmentState> emit) {
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return true;
    }
    return false;
  }

  void _finish(SecureShipmentEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}
