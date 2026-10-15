import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../data/business_point_repository.dart';
import '../../domain/business_point_models.dart';
import 'business_point_event.dart';
import 'business_point_state.dart';

export 'business_point_event.dart';
export 'business_point_state.dart';

class BusinessPointBloc extends Bloc<BusinessPointEvent, BusinessPointState> {
  BusinessPointBloc(this._repository) : super(const BusinessPointState()) {
    on<BusinessPointStarted>(_onStarted);
    on<BusinessPointBusinessSelected>(_onBusiness);
    on<BusinessPointTerminalsRequested>(_onTerminals);
    on<BusinessPointTerminalSelected>(_onTerminal);
    on<BusinessPointPrintChanged>(_onPrint);
    on<BusinessPointChargeRequested>(_onCharge, transformer: droppable());
    on<BusinessPointPollRequested>(_onPoll);
    on<BusinessPointCancelRequested>(_onCancel, transformer: droppable());
    on<BusinessPointResetRequested>(_onReset);
  }

  final BusinessPointRepository _repository;
  Timer? _pollTimer;
  int _pollGeneration = 0;

  Future<void> run(BusinessPointEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onStarted(
    BusinessPointStarted event,
    Emitter<BusinessPointState> emit,
  ) async {
    emit(state.copyWith(status: BusinessPointStatus.loading, clearError: true));
    final preset = event.businessId;
    if (preset != null && preset > 0) {
      emit(state.copyWith(businessId: preset));
      await _loadTerminals(emit);
      _finish(event, null);
      return;
    }
    final clubs = await _repository.myBusinesses();
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    var businessId = state.businessId;
    String? error;
    clubs.when(
      success: (items) {
        businessId = items.isEmpty ? null : items.first.id;
        emit(
          state.copyWith(
            clubs: items,
            businessId: businessId,
            clearBusiness: businessId == null,
          ),
        );
      },
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    if (error != null) {
      emit(
        state.copyWith(
          status: BusinessPointStatus.failure,
          errorMessage: error,
        ),
      );
      _finish(event, null);
      return;
    }
    if (businessId != null) {
      await _loadTerminals(emit);
    } else if (!isClosed && !emit.isDone) {
      emit(state.copyWith(status: BusinessPointStatus.ready));
    }
    _finish(event, null);
  }

  Future<void> _onTerminals(
    BusinessPointTerminalsRequested event,
    Emitter<BusinessPointState> emit,
  ) async {
    await _loadTerminals(emit);
    _finish(event, null);
  }

  Future<void> _onBusiness(
    BusinessPointBusinessSelected event,
    Emitter<BusinessPointState> emit,
  ) async {
    emit(
      state.copyWith(
        businessId: event.businessId,
        clearTerminal: true,
        clearError: true,
      ),
    );
    await _loadTerminals(emit);
    _finish(event, null);
  }

  void _onTerminal(
    BusinessPointTerminalSelected event,
    Emitter<BusinessPointState> emit,
  ) {
    final chargeable = state.terminals?.chargeable ?? const <PointTerminal>[];
    final terminal = chargeable
        .where((item) => item.terminalId == event.terminalId)
        .firstOrNull;
    emit(state.copyWith(terminal: terminal, clearTerminal: terminal == null));
    _finish(event, null);
  }

  void _onPrint(
    BusinessPointPrintChanged event,
    Emitter<BusinessPointState> emit,
  ) {
    emit(state.copyWith(printTicket: event.printTicket));
    _finish(event, null);
  }

  Future<void> _onCharge(
    BusinessPointChargeRequested event,
    Emitter<BusinessPointState> emit,
  ) async {
    final businessId = state.businessId;
    final terminal = state.terminal;
    final amount = int.tryParse(event.amountText.replaceAll(RegExp(r'\D'), ''));
    if (businessId == null || terminal == null) {
      _finish(event, null);
      return;
    }
    if (amount == null || amount <= 0) {
      emit(
        state.copyWith(
          errorMessage: 'Ingresa un monto entero (sin decimales).',
          status: BusinessPointStatus.failure,
        ),
      );
      _finish(event, null);
      return;
    }
    emit(state.copyWith(charging: true, clearError: true));
    final description = event.description.trim();
    final result = await _repository.createOrder(
      businessId: businessId,
      terminalId: terminal.terminalId,
      amount: amount,
      currency: state.terminals?.currency ?? 'CLP',
      idempotencyKey: IdempotencyKey.generate(),
      description: description.isEmpty ? null : description,
      printOnTerminal: state.printTicket ? 'seller_ticket' : 'no_ticket',
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (order) {
        emit(
          state.copyWith(
            order: order,
            charging: false,
            status: BusinessPointStatus.ready,
            clearError: true,
          ),
        );
        _schedulePoll();
      },
      failure: (error) => emit(
        state.copyWith(
          charging: false,
          status: BusinessPointStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
    _finish(event, null);
  }

  void _schedulePoll() {
    _pollTimer?.cancel();
    final generation = ++_pollGeneration;
    _pollTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!isClosed && generation == _pollGeneration) {
        add(BusinessPointPollRequested());
      }
    });
  }

  Future<void> _onPoll(
    BusinessPointPollRequested event,
    Emitter<BusinessPointState> emit,
  ) async {
    final current = state.order;
    final businessId = state.businessId;
    if (current == null || businessId == null || current.isTerminalState) {
      _finish(event, null);
      return;
    }
    final result = await _repository.getOrder(
      businessId: businessId,
      orderId: current.id,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (order) {
        emit(state.copyWith(order: order));
        if (!order.isTerminalState) _schedulePoll();
      },
      failure: (_) {
        if (state.order != null && !state.order!.isTerminalState) {
          _schedulePoll();
        }
      },
    );
    _finish(event, null);
  }

  Future<void> _onCancel(
    BusinessPointCancelRequested event,
    Emitter<BusinessPointState> emit,
  ) async {
    final order = state.order;
    final businessId = state.businessId;
    if (order == null || businessId == null || !order.canCancelFromApp) {
      _finish(event, null);
      return;
    }
    _pollGeneration++;
    _pollTimer?.cancel();
    emit(state.copyWith(charging: true, clearError: true));
    final result = await _repository.cancelOrder(
      businessId: businessId,
      orderId: order.id,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (value) => emit(
        state.copyWith(order: value, charging: false, clearError: true),
      ),
      failure: (error) => emit(
        state.copyWith(
          charging: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
    _finish(event, null);
  }

  void _onReset(
    BusinessPointResetRequested event,
    Emitter<BusinessPointState> emit,
  ) {
    _pollGeneration++;
    _pollTimer?.cancel();
    emit(state.copyWith(clearOrder: true, clearError: true, charging: false));
    _finish(event, null);
  }

  Future<void> _loadTerminals(Emitter<BusinessPointState> emit) async {
    final businessId = state.businessId;
    if (businessId == null) {
      emit(state.copyWith(status: BusinessPointStatus.ready));
      return;
    }
    emit(state.copyWith(status: BusinessPointStatus.loading, clearError: true));
    final result = await _repository.terminals(businessId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) {
        final chargeable = value.chargeable;
        final currentId = state.terminal?.terminalId;
        final terminal =
            chargeable.where((item) => item.terminalId == currentId).firstOrNull ??
            chargeable.firstOrNull;
        emit(
          state.copyWith(
            status: BusinessPointStatus.ready,
            terminals: value,
            terminal: terminal,
            clearTerminal: terminal == null,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: BusinessPointStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _finish(BusinessPointEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }

  @override
  Future<void> close() {
    _pollTimer?.cancel();
    return super.close();
  }
}
