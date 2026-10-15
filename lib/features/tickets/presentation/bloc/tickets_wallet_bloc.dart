import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/models/ticket_models.dart';
import '../../domain/repositories/tickets_repository.dart';
import 'tickets_wallet_event.dart';
import 'tickets_wallet_state.dart';

export 'tickets_wallet_event.dart';

class TicketsWalletBloc extends Bloc<TicketsWalletEvent, TicketsWalletState> {
  TicketsWalletBloc(this._repository) : super(const TicketsWalletState()) {
    on<TicketsWalletLoad>(_onLoad, transformer: restartable());
    on<TicketsWalletLoadDetail>(_onLoadDetail, transformer: restartable());
    on<TicketsWalletCancel>(_onCancel, transformer: droppable());
    on<TicketsWalletRefund>(_onRefund, transformer: droppable());
    on<TicketsWalletGift>(_onGift, transformer: droppable());
    on<TicketsWalletRespondGift>(_onRespondGift, transformer: droppable());
  }

  final TicketsRepository _repository;

  Future<void> _onLoad(
    TicketsWalletLoad event,
    Emitter<TicketsWalletState> emit,
  ) async {
    emit(
      state.copyWith(
        status: TicketsWalletStatus.loading,
        clearError: true,
        action: TicketsWalletAction.none,
      ),
    );
    final active = await _repository.walletTickets();
    if (isClosed || emit.isDone) return;
    final history = await _repository.walletHistory();
    if (isClosed || emit.isDone) return;

    final errors = <String>[];
    final activeItems = active.when(
      success: (value) => value,
      failure: (error) {
        errors.add(UserErrorMessage.from(error));
        return const <WalletTicket>[];
      },
    );
    final historyItems = history.when(
      success: (value) => value,
      failure: (error) {
        errors.add(UserErrorMessage.from(error));
        return const <WalletTicket>[];
      },
    );
    if (errors.isNotEmpty && activeItems.isEmpty && historyItems.isEmpty) {
      emit(
        state.copyWith(
          status: TicketsWalletStatus.failure,
          errorMessage: errors.first,
          active: const [],
          history: const [],
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        status: activeItems.isEmpty && historyItems.isEmpty
            ? TicketsWalletStatus.empty
            : TicketsWalletStatus.loaded,
        active: activeItems,
        history: historyItems,
        clearError: true,
      ),
    );
  }

  Future<void> _onLoadDetail(
    TicketsWalletLoadDetail event,
    Emitter<TicketsWalletState> emit,
  ) async {
    emit(
      state.copyWith(
        status: TicketsWalletStatus.loading,
        clearError: true,
        action: TicketsWalletAction.none,
      ),
    );
    final result = await _repository.walletTicket(event.ticketId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (ticket) => emit(
        state.copyWith(
          status: TicketsWalletStatus.loaded,
          ticket: ticket,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: TicketsWalletStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onCancel(
    TicketsWalletCancel event,
    Emitter<TicketsWalletState> emit,
  ) async {
    await _mutate(
      emit,
      ticketId: event.ticketId,
      run: () => _repository.cancelTicket(event.ticketId),
      action: TicketsWalletAction.cancelled,
      successMessage: 'Entrada cancelada.',
    );
  }

  Future<void> _onRefund(
    TicketsWalletRefund event,
    Emitter<TicketsWalletState> emit,
  ) async {
    await _mutate(
      emit,
      ticketId: event.ticketId,
      run: () => _repository.refundTicket(event.ticketId),
      action: TicketsWalletAction.refunded,
      successMessage: 'Reembolso solicitado.',
    );
  }

  Future<void> _onGift(
    TicketsWalletGift event,
    Emitter<TicketsWalletState> emit,
  ) async {
    await _mutate(
      emit,
      ticketId: event.ticketId,
      run: () => _repository.giftTicket(
        ticketId: event.ticketId,
        recipientUserId: event.recipientUserId,
        recipientCiervoUserCode: event.recipientCiervoUserCode,
        message: 'Te regalo esta entrada',
      ),
      action: TicketsWalletAction.gifted,
      successMessage: 'Entrada enviada a ${event.recipientName}.',
    );
  }

  Future<void> _onRespondGift(
    TicketsWalletRespondGift event,
    Emitter<TicketsWalletState> emit,
  ) async {
    await _mutate(
      emit,
      ticketId: event.ticketId,
      run: () => event.accept
          ? _repository.acceptTicketGift(event.giftId)
          : _repository.rejectTicketGift(event.giftId),
      action: event.accept
          ? TicketsWalletAction.accepted
          : TicketsWalletAction.rejected,
      successMessage: event.accept ? 'Entrada aceptada.' : 'Regalo rechazado.',
    );
  }

  Future<void> _mutate<T>(
    Emitter<TicketsWalletState> emit, {
    required String ticketId,
    required Future<Result<T>> Function() run,
    required TicketsWalletAction action,
    required String successMessage,
  }) async {
    emit(
      state.copyWith(
        status: TicketsWalletStatus.submitting,
        clearError: true,
        action: TicketsWalletAction.none,
        clearActionMessage: true,
      ),
    );
    final result = await run();
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (_) async {
        final reloaded = await _repository.walletTicket(ticketId);
        if (isClosed || emit.isDone) return;
        final ticket = reloaded.when(
          success: (value) => value,
          failure: (_) => state.ticket,
        );
        emit(
          state.copyWith(
            status: TicketsWalletStatus.loaded,
            ticket: ticket,
            action: action,
            actionMessage: successMessage,
            actionToken: state.actionToken + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) async {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            status: TicketsWalletStatus.loaded,
            action: TicketsWalletAction.failed,
            actionMessage: UserErrorMessage.from(error),
            actionToken: state.actionToken + 1,
          ),
        );
      },
    );
  }
}
