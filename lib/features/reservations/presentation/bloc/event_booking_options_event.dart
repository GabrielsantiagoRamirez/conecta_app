sealed class EventBookingOptionsEvent {
  const EventBookingOptionsEvent();
}

final class EventBookingOptionsLoad extends EventBookingOptionsEvent {
  const EventBookingOptionsLoad(this.eventId);

  final int eventId;
}
