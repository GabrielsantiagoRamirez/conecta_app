import '../../domain/models/ticket_models.dart';

sealed class TicketsCheckoutEvent {
  const TicketsCheckoutEvent();
}

final class TicketsCheckoutLoad extends TicketsCheckoutEvent {
  const TicketsCheckoutLoad(this.eventId);

  final String eventId;
}

final class TicketsCheckoutPay extends TicketsCheckoutEvent {
  const TicketsCheckoutPay({
    required this.eventId,
    required this.quantity,
    required this.paymentMethod,
    this.ticketTypeId,
    this.holdId,
    this.seatIds = const [],
  });

  final String eventId;
  final int quantity;
  final TicketPaymentMethod paymentMethod;
  final String? ticketTypeId;
  final String? holdId;
  final List<String> seatIds;
}
