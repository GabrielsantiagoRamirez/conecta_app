import '../../domain/entities/booking.dart';

enum EventBookingOptionsStatus { initial, loading, loaded, empty, failure }

class EventBookingOptionsState {
  const EventBookingOptionsState({
    this.status = EventBookingOptionsStatus.initial,
    this.options = const [],
    this.errorMessage,
  });

  final EventBookingOptionsStatus status;
  final List<EventBookingOption> options;
  final String? errorMessage;
}
