import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/pin_p2p_service.dart';
import '../../domain/entities/pin_p2p_result.dart';
import 'pin_p2p_event.dart';
import 'pin_p2p_state.dart';

export 'pin_p2p_event.dart';
export 'pin_p2p_state.dart';

class PinP2PBloc extends Bloc<PinP2PEvent, PinP2PState> {
  PinP2PBloc(this._p2p) : super(const PinP2PState()) {
    on<PinP2PDirectorySelected>(_onDirectory);
    on<PinP2PPayerLabeled>(_onPayer);
    on<PinP2PNotice>(_onNotice);
    on<PinP2PVerifyRequested>(_onVerify);
    on<PinP2PPayRequested>(_onPay, transformer: droppable());
  }

  final PinP2PService _p2p;

  Future<void> run(PinP2PEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<T> runFor<T>(PinP2PEvent event) async {
    add(event);
    final value = await event.completer.future;
    return value as T;
  }

  void _onDirectory(
    PinP2PDirectorySelected event,
    Emitter<PinP2PState> emit,
  ) {
    emit(state.copyWith(directoryAction: event.action));
    _finish(event, null);
  }

  void _onPayer(PinP2PPayerLabeled event, Emitter<PinP2PState> emit) {
    emit(
      state.copyWith(
        payerLabel: event.label,
        clearPayer: event.label == null,
        clearError: true,
      ),
    );
    _finish(event, null);
  }

  void _onNotice(PinP2PNotice event, Emitter<PinP2PState> emit) {
    emit(
      state.copyWith(
        errorMessage: event.message,
        clearError: event.message == null,
        clearVerify: true,
        busy: false,
      ),
    );
    _finish(event, null);
  }

  Future<void> _onVerify(
    PinP2PVerifyRequested event,
    Emitter<PinP2PState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true, clearVerify: true));
    final result = await _p2p.verify(
      paymentPinId: event.paymentPinId,
      pin: event.pin,
      amount: event.amount,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (value) {
        if (value.valid) {
          final name = value.payerName?.trim();
          emit(
            state.copyWith(
              busy: false,
              verifyMessage: name != null && name.isNotEmpty
                  ? 'PIN válido · $name'
                  : 'PIN válido. Puedes cobrar.',
              payerLabel: name != null && name.isNotEmpty ? name : state.payerLabel,
              effect: PinP2PEffect.verified,
              effectSerial: state.effectSerial + 1,
              clearError: true,
            ),
          );
        } else {
          emit(
            state.copyWith(
              busy: false,
              errorMessage: value.message ?? 'PIN incorrecto, bloqueado o expirado.',
              effect: PinP2PEffect.failed,
              effectSerial: state.effectSerial + 1,
            ),
          );
        }
      },
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PinP2PEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, null);
  }

  Future<void> _onPay(
    PinP2PPayRequested event,
    Emitter<PinP2PState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _p2p.pay(
      paymentPinId: event.paymentPinId,
      pin: event.pin,
      amount: event.amount,
      description: event.description,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    PinP2PPayResult? paid;
    result.when(
      success: (value) {
        if (!value.success) {
          emit(
            state.copyWith(
              busy: false,
              errorMessage: value.message ?? 'No se pudo completar el cobro.',
              effect: PinP2PEffect.failed,
              effectSerial: state.effectSerial + 1,
            ),
          );
          return;
        }
        paid = value;
        emit(
          state.copyWith(
            busy: false,
            lastPay: value,
            effect: PinP2PEffect.paid,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PinP2PEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, paid);
  }

  void _finish(PinP2PEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}
