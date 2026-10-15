import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/booking_repository.dart';
import 'reservation_create_event.dart';
import 'reservation_create_state.dart';

export 'reservation_create_event.dart';

class ReservationCreateBloc
    extends Bloc<ReservationCreateEvent, ReservationCreateState> {
  ReservationCreateBloc(this._repository)
    : super(const ReservationCreateState()) {
    on<ReservationCreateRequested>(_onCreate, transformer: droppable());
    on<ReservationRefreshByCode>(_onRefresh, transformer: droppable());
  }

  final BookingRepository _repository;

  Future<void> _onCreate(
    ReservationCreateRequested event,
    Emitter<ReservationCreateState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ReservationCreateStatus.submitting,
        clearError: true,
        notice: ReservationCreateNotice.none,
      ),
    );
    final result = await _repository.createBusinessReservation(
      businessId: event.businessId,
      reservableOptionId: event.reservableOptionId,
      date: event.date,
      time: event.time,
      peopleCount: event.peopleCount,
      notes: event.notes,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (booking) => emit(
        state.copyWith(
          status: ReservationCreateStatus.idle,
          booking: booking,
          notice: ReservationCreateNotice.created,
          noticeToken: state.noticeToken + 1,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: ReservationCreateStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          notice: ReservationCreateNotice.failed,
          noticeToken: state.noticeToken + 1,
        ),
      ),
    );
  }

  Future<void> _onRefresh(
    ReservationRefreshByCode event,
    Emitter<ReservationCreateState> emit,
  ) async {
    final code = event.code.trim();
    if (code.isEmpty) {
      emit(state.copyWith(refreshToken: state.refreshToken + 1));
      return;
    }
    final result = await _repository.getByCode(code);
    if (isClosed || emit.isDone) return;
    final booking = result.when(
      success: (value) => value,
      failure: (_) => state.booking,
    );
    emit(
      state.copyWith(booking: booking, refreshToken: state.refreshToken + 1),
    );
  }
}
