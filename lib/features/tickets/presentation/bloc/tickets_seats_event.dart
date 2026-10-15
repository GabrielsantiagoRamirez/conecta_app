sealed class TicketsSeatsEvent {
  const TicketsSeatsEvent();
}

final class TicketsSeatsLoad extends TicketsSeatsEvent {
  const TicketsSeatsLoad(this.eventId);

  final String eventId;
}

final class TicketsSeatsReserve extends TicketsSeatsEvent {
  const TicketsSeatsReserve({required this.eventId, required this.seatIds});

  final String eventId;
  final List<String> seatIds;
}

final class TicketsSeatsRelease extends TicketsSeatsEvent {
  const TicketsSeatsRelease({required this.eventId, required this.holdId});

  final String eventId;
  final String holdId;
}
