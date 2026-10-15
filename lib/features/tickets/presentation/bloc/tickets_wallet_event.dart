sealed class TicketsWalletEvent {
  const TicketsWalletEvent();
}

final class TicketsWalletLoad extends TicketsWalletEvent {
  const TicketsWalletLoad();
}

final class TicketsWalletLoadDetail extends TicketsWalletEvent {
  const TicketsWalletLoadDetail(this.ticketId);

  final String ticketId;
}

final class TicketsWalletCancel extends TicketsWalletEvent {
  const TicketsWalletCancel(this.ticketId);

  final String ticketId;
}

final class TicketsWalletRefund extends TicketsWalletEvent {
  const TicketsWalletRefund(this.ticketId);

  final String ticketId;
}

final class TicketsWalletGift extends TicketsWalletEvent {
  const TicketsWalletGift({
    required this.ticketId,
    required this.recipientName,
    this.recipientUserId,
    this.recipientCiervoUserCode,
  });

  final String ticketId;
  final String recipientName;
  final int? recipientUserId;
  final String? recipientCiervoUserCode;
}

final class TicketsWalletRespondGift extends TicketsWalletEvent {
  const TicketsWalletRespondGift({
    required this.ticketId,
    required this.giftId,
    required this.accept,
  });

  final String ticketId;
  final String giftId;
  final bool accept;
}
