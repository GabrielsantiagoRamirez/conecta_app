import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/models/ticket_models.dart';
import '../../domain/repositories/tickets_repository.dart';
import 'tickets_detail_event.dart';
import 'tickets_detail_state.dart';

export 'tickets_detail_event.dart';

class TicketsDetailBloc extends Bloc<TicketsDetailEvent, TicketsDetailState> {
  TicketsDetailBloc(this._repository) : super(const TicketsDetailState()) {
    on<TicketsDetailLoad>(_onLoad, transformer: restartable());
    on<TicketsDetailCheckSeats>(_onCheckSeats, transformer: droppable());
  }

  final TicketsRepository _repository;

  Future<void> _onLoad(
    TicketsDetailLoad event,
    Emitter<TicketsDetailState> emit,
  ) async {
    emit(const TicketsDetailState(status: TicketsDetailStatus.loading));
    final result = await _repository.eventDetail(event.eventId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (detail) => emit(
        TicketsDetailState(status: TicketsDetailStatus.loaded, detail: detail),
      ),
      failure: (error) => emit(
        TicketsDetailState(
          status: TicketsDetailStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onCheckSeats(
    TicketsDetailCheckSeats event,
    Emitter<TicketsDetailState> emit,
  ) async {
    final detail = state.detail;
    emit(
      state.copyWith(status: TicketsDetailStatus.submitting, clearError: true),
    );
    final seatsResult = await _repository.seats(event.eventId);
    if (isClosed || emit.isDone) return;
    final seats = seatsResult.when(
      success: (value) => value,
      failure: (_) => const <TicketSeat>[],
    );
    final next = seats.isNotEmpty || event.hasSeatingPlan
        ? TicketsDetailNext.seats
        : TicketsDetailNext.checkout;
    emit(
      state.copyWith(
        status: TicketsDetailStatus.loaded,
        detail: detail,
        next: next,
        nextToken: state.nextToken + 1,
      ),
    );
  }
}
