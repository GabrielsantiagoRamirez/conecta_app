sealed class ReservationPrepaymentEvent {
  const ReservationPrepaymentEvent();
}

final class ReservationPrepaymentCreate extends ReservationPrepaymentEvent {
  const ReservationPrepaymentCreate({
    required this.bookingId,
    required this.businessId,
  });

  final String bookingId;
  final String businessId;
}

final class ReservationPrepaymentCheck extends ReservationPrepaymentEvent {
  const ReservationPrepaymentCheck();
}
