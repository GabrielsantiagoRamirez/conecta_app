sealed class ReservationCreateEvent {
  const ReservationCreateEvent();
}

final class ReservationCreateRequested extends ReservationCreateEvent {
  const ReservationCreateRequested({
    required this.businessId,
    required this.reservableOptionId,
    required this.date,
    required this.time,
    required this.peopleCount,
    this.notes,
  });

  final String businessId;
  final int reservableOptionId;
  final DateTime date;
  final String time;
  final int peopleCount;
  final String? notes;
}

final class ReservationRefreshByCode extends ReservationCreateEvent {
  const ReservationRefreshByCode(this.code);

  final String code;
}
