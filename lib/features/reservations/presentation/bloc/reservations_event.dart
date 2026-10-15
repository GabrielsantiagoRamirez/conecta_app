sealed class ReservationsEvent {
  const ReservationsEvent();
}

final class ReservationsLoad extends ReservationsEvent {
  const ReservationsLoad();
}

final class ReservationsLookup extends ReservationsEvent {
  const ReservationsLookup(this.query);

  final String query;
}

final class ReservationsInviteGuests extends ReservationsEvent {
  const ReservationsInviteGuests({
    required this.bookingId,
    this.userIds = const [],
    this.ciervoUserCodes = const [],
  });

  final int bookingId;
  final List<int> userIds;
  final List<String> ciervoUserCodes;
}

final class ReservationsRespondGuest extends ReservationsEvent {
  const ReservationsRespondGuest({
    required this.bookingId,
    required this.accept,
  });

  final int bookingId;
  final bool accept;
}
