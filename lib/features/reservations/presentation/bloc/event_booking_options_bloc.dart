import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/booking_repository.dart';
import 'event_booking_options_event.dart';
import 'event_booking_options_state.dart';

export 'event_booking_options_event.dart';

class EventBookingOptionsBloc
    extends Bloc<EventBookingOptionsEvent, EventBookingOptionsState> {
  EventBookingOptionsBloc(this._repository)
    : super(const EventBookingOptionsState()) {
    on<EventBookingOptionsLoad>(_onLoad, transformer: restartable());
  }

  final BookingRepository _repository;

  Future<void> _onLoad(
    EventBookingOptionsLoad event,
    Emitter<EventBookingOptionsState> emit,
  ) async {
    emit(
      const EventBookingOptionsState(status: EventBookingOptionsStatus.loading),
    );
    final result = await _repository.getEventOptions(event.eventId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (options) => emit(
        EventBookingOptionsState(
          status: options.isEmpty
              ? EventBookingOptionsStatus.empty
              : EventBookingOptionsStatus.loaded,
          options: options,
        ),
      ),
      failure: (error) => emit(
        EventBookingOptionsState(
          status: EventBookingOptionsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }
}
