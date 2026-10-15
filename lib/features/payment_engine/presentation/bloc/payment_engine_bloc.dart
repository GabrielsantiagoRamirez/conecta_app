import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/payment_engine_repository.dart';
import '../../domain/payment_engine_models.dart';
import 'payment_engine_event.dart';
import 'payment_engine_state.dart';

export 'payment_engine_event.dart';
export 'payment_engine_state.dart';

class PaymentEngineBloc extends Bloc<PaymentEngineEvent, PaymentEngineState> {
  PaymentEngineBloc(this._repository, {PaymentEngineRequest? request})
    : super(
        PaymentEngineState(
          request: request,
          status: request == null
              ? PaymentEngineStatus.initial
              : PaymentEngineStatus.ready,
        ),
      ) {
    on<PaymentEngineInboxRequested>(_onInbox);
    on<PaymentEngineResolveRequested>(_onResolve);
    on<PaymentEngineCreateRequested>(_onCreate, transformer: droppable());
    on<PaymentEngineModeChanged>(_onMode);
    on<PaymentEngineGeneratePinChanged>(_onGeneratePin);
    on<PaymentEngineDirectoryChanged>(_onDirectory);
    on<PaymentEnginePayerLabeled>(_onPayerLabel);
    on<PaymentEngineUpdateAmountRequested>(_onUpdateAmount);
    on<PaymentEnginePayRequested>(_onPay, transformer: droppable());
    on<PaymentEngineAuthorizeRequested>(
      _onAuthorize,
      transformer: droppable(),
    );
    on<PaymentEngineRejectRequested>(_onReject, transformer: droppable());
    on<PaymentEngineCancelRequested>(_onCancel, transformer: droppable());
  }

  final PaymentEngineRepository _repository;

  Future<void> run(PaymentEngineEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<T> runFor<T>(PaymentEngineEvent event) async {
    add(event);
    final value = await event.completer.future;
    return value as T;
  }

  Future<void> _onInbox(
    PaymentEngineInboxRequested event,
    Emitter<PaymentEngineState> emit,
  ) async {
    emit(
      state.copyWith(
        status: PaymentEngineStatus.loading,
        clearError: true,
        busy: true,
      ),
    );
    final inbox = await _repository.inbox();
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    final auth = await _repository.pendingAuthorizations();
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    final sent = await _repository.sent();
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }

    var error = state.errorMessage;
    List<PaymentEngineRequest> inboxItems = state.inbox;
    List<PaymentEngineRequest> authItems = state.authorizations;
    List<PaymentEngineRequest> sentItems = state.sent;
    inbox.when(
      success: (value) => inboxItems = value,
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    auth.when(
      success: (value) => authItems = value,
      failure: (failure) => error ??= UserErrorMessage.from(failure),
    );
    sent.when(
      success: (value) => sentItems = value,
      failure: (failure) => error ??= UserErrorMessage.from(failure),
    );
    emit(
      state.copyWith(
        status: error == null
            ? PaymentEngineStatus.ready
            : PaymentEngineStatus.failure,
        busy: false,
        inbox: inboxItems,
        authorizations: authItems,
        sent: sentItems,
        errorMessage: error,
        clearError: error == null,
      ),
    );
    _finish(event, null);
  }

  Future<void> _onResolve(
    PaymentEngineResolveRequested event,
    Emitter<PaymentEngineState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.resolvePublic(
      token: event.token,
      payload: event.payload,
      pin: event.pin,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    PaymentEngineRequest? request;
    result.when(
      success: (value) {
        request = value;
        emit(
          state.copyWith(
            status: PaymentEngineStatus.ready,
            busy: false,
            request: value,
            effect: PaymentEngineEffect.resolved,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: PaymentEngineStatus.failure,
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PaymentEngineEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, request);
  }

  Future<void> _onCreate(
    PaymentEngineCreateRequested event,
    Emitter<PaymentEngineState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.create(event.command);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    PaymentEngineRequest? created;
    result.when(
      success: (value) {
        created = value;
        emit(
          state.copyWith(
            status: PaymentEngineStatus.ready,
            busy: false,
            request: value,
            effect: PaymentEngineEffect.created,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PaymentEngineEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, created);
  }

  void _onMode(
    PaymentEngineModeChanged event,
    Emitter<PaymentEngineState> emit,
  ) {
    emit(state.copyWith(mode: event.mode));
    _finish(event, event.mode);
  }

  void _onGeneratePin(
    PaymentEngineGeneratePinChanged event,
    Emitter<PaymentEngineState> emit,
  ) {
    emit(state.copyWith(generatePin: event.generatePin));
    _finish(event, event.generatePin);
  }

  void _onDirectory(
    PaymentEngineDirectoryChanged event,
    Emitter<PaymentEngineState> emit,
  ) {
    emit(state.copyWith(directoryAction: event.action));
    _finish(event, event.action);
  }

  void _onPayerLabel(
    PaymentEnginePayerLabeled event,
    Emitter<PaymentEngineState> emit,
  ) {
    emit(
      state.copyWith(
        payerLabel: event.label,
        clearPayerLabel: event.label == null,
      ),
    );
    _finish(event, event.label);
  }

  Future<void> _onUpdateAmount(
    PaymentEngineUpdateAmountRequested event,
    Emitter<PaymentEngineState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.updateAmount(event.id, amount: event.amount);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    PaymentEngineRequest? updated;
    result.when(
      success: (value) {
        updated = value;
        emit(
          state.copyWith(
            busy: false,
            request: value,
            effect: PaymentEngineEffect.amountUpdated,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PaymentEngineEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, updated);
  }

  Future<void> _onPay(
    PaymentEnginePayRequested event,
    Emitter<PaymentEngineState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.pay(event.id);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    PaymentEngineRequest? paid;
    result.when(
      success: (value) {
        paid = value;
        emit(
          state.copyWith(
            busy: false,
            request: value,
            effect: PaymentEngineEffect.paid,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PaymentEngineEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, paid);
  }

  Future<void> _onAuthorize(
    PaymentEngineAuthorizeRequested event,
    Emitter<PaymentEngineState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.authorize(event.id);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    PaymentEngineRequest? authorized;
    result.when(
      success: (value) {
        authorized = value;
        emit(
          state.copyWith(
            busy: false,
            request: value,
            effect: PaymentEngineEffect.authorized,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PaymentEngineEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, authorized);
  }

  Future<void> _onReject(
    PaymentEngineRejectRequested event,
    Emitter<PaymentEngineState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.reject(event.id, reason: event.reason);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    var ok = false;
    result.when(
      success: (value) {
        ok = true;
        emit(
          state.copyWith(
            busy: false,
            request: value,
            effect: PaymentEngineEffect.rejected,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PaymentEngineEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, ok);
  }

  Future<void> _onCancel(
    PaymentEngineCancelRequested event,
    Emitter<PaymentEngineState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final result = await _repository.cancel(event.id);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    var ok = false;
    result.when(
      success: (value) {
        ok = true;
        emit(
          state.copyWith(
            busy: false,
            request: value,
            effect: PaymentEngineEffect.cancelled,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          effect: PaymentEngineEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, ok);
  }

  void _finish(PaymentEngineEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}
