import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../domain/models/ticket_models.dart';
import '../../domain/repositories/tickets_repository.dart';
import 'tickets_checkout_event.dart';
import 'tickets_checkout_state.dart';

export 'tickets_checkout_event.dart';

class TicketsCheckoutBloc
    extends Bloc<TicketsCheckoutEvent, TicketsCheckoutState> {
  TicketsCheckoutBloc(this._repository) : super(const TicketsCheckoutState()) {
    on<TicketsCheckoutLoad>(_onLoad, transformer: restartable());
    on<TicketsCheckoutPay>(_onPay, transformer: droppable());
  }

  final TicketsRepository _repository;

  Future<void> _onLoad(
    TicketsCheckoutLoad event,
    Emitter<TicketsCheckoutState> emit,
  ) async {
    emit(const TicketsCheckoutState(status: TicketsCheckoutStatus.loading));
    final result = await _repository.eventDetail(event.eventId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (detail) => emit(
        TicketsCheckoutState(
          status: TicketsCheckoutStatus.loaded,
          detail: detail,
        ),
      ),
      failure: (error) => emit(
        TicketsCheckoutState(
          status: TicketsCheckoutStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onPay(
    TicketsCheckoutPay event,
    Emitter<TicketsCheckoutState> emit,
  ) async {
    final detail = state.detail;
    emit(
      state.copyWith(
        status: TicketsCheckoutStatus.submitting,
        clearError: true,
      ),
    );
    final createResult = await _repository.createTicket(
      CreateTicketCommand(
        eventId: event.eventId,
        tickets: event.quantity,
        seatIds: event.seatIds,
        holdId: event.holdId,
        ticketTypeId: event.ticketTypeId,
        idempotencyKey: IdempotencyKey.generate(),
      ),
    );
    if (isClosed || emit.isDone) return;
    await createResult.when(
      success: (order) async {
        final payResult = await _repository.payTicket(
          PayTicketCommand(
            ticketId: order.ticketId,
            paymentMethod: event.paymentMethod,
            idempotencyKey: IdempotencyKey.generate(),
          ),
        );
        if (isClosed || emit.isDone) return;
        payResult.when(
          success: (paid) => emit(
            state.copyWith(
              status: TicketsCheckoutStatus.loaded,
              detail: detail,
              paidTicketId: paid.ticketId,
              payToken: state.payToken + 1,
              clearError: true,
            ),
          ),
          failure: (error) => emit(
            state.copyWith(
              status: TicketsCheckoutStatus.loaded,
              detail: detail,
              errorMessage: UserErrorMessage.from(error),
            ),
          ),
        );
      },
      failure: (error) async {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            status: TicketsCheckoutStatus.loaded,
            detail: detail,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }
}
