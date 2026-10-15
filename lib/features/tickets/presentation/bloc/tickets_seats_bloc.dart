import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/repositories/tickets_repository.dart';
import 'tickets_seats_event.dart';
import 'tickets_seats_state.dart';

export 'tickets_seats_event.dart';

class TicketsSeatsBloc extends Bloc<TicketsSeatsEvent, TicketsSeatsState> {
  TicketsSeatsBloc(this._repository) : super(const TicketsSeatsState()) {
    on<TicketsSeatsLoad>(_onLoad, transformer: restartable());
    on<TicketsSeatsReserve>(_onReserve, transformer: droppable());
    on<TicketsSeatsRelease>(_onRelease, transformer: droppable());
  }

  final TicketsRepository _repository;

  Future<void> _onLoad(
    TicketsSeatsLoad event,
    Emitter<TicketsSeatsState> emit,
  ) async {
    emit(const TicketsSeatsState(status: TicketsSeatsStatus.loading));
    final result = await _repository.seats(event.eventId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (seats) => emit(
        TicketsSeatsState(
          status: seats.isEmpty
              ? TicketsSeatsStatus.empty
              : TicketsSeatsStatus.loaded,
          seats: seats,
        ),
      ),
      failure: (error) => emit(
        TicketsSeatsState(
          status: TicketsSeatsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onReserve(
    TicketsSeatsReserve event,
    Emitter<TicketsSeatsState> emit,
  ) async {
    emit(
      state.copyWith(status: TicketsSeatsStatus.submitting, clearError: true),
    );
    final result = await _repository.reserveSeats(event.eventId, event.seatIds);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (hold) => emit(
        state.copyWith(
          status: TicketsSeatsStatus.loaded,
          holdId: hold.holdId,
          reserveToken: state.reserveToken + 1,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: TicketsSeatsStatus.loaded,
          errorMessage: UserErrorMessage.from(error),
          clearHold: true,
        ),
      ),
    );
  }

  Future<void> _onRelease(
    TicketsSeatsRelease event,
    Emitter<TicketsSeatsState> emit,
  ) async {
    if (event.holdId.isEmpty) return;
    await _repository.releaseSeats(event.eventId, event.holdId);
    if (isClosed || emit.isDone) return;
    if (state.holdId == event.holdId) {
      emit(state.copyWith(clearHold: true));
    }
  }
}
