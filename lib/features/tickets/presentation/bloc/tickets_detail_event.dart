sealed class TicketsDetailEvent {
  const TicketsDetailEvent();
}

final class TicketsDetailLoad extends TicketsDetailEvent {
  const TicketsDetailLoad(this.eventId);

  final String eventId;
}

final class TicketsDetailCheckSeats extends TicketsDetailEvent {
  const TicketsDetailCheckSeats(this.eventId, {required this.hasSeatingPlan});

  final String eventId;
  final bool hasSeatingPlan;
}
