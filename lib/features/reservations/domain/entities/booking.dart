import '../../../receipts/domain/entities/action_confirmation.dart';

class Booking {
  const Booking({
    required this.id,
    required this.publicCode,
    required this.status,
    required this.bookingType,
    required this.peopleCount,
    required this.currency,
    this.businessId,
    this.bookingDate,
    this.businessName,
    this.categoryName,
    this.city,
    this.time,
    this.businessLogoUrl,
    this.totalAmount,
    this.requiresPrepayment = false,
    this.prepaymentAmount,
    this.qrId,
    this.qrPayload,
    this.qrExpiresAt,
    this.confirmation,
    this.conversationId,
    this.role,
    this.guestStatus,
    this.guests = const [],
  });

  final int id;
  final String publicCode;
  final String status;
  final String bookingType;
  final int peopleCount;
  final String currency;
  final int? businessId;
  final DateTime? bookingDate;
  final String? businessName;
  final String? categoryName;
  final String? city;
  final String? time;
  final String? businessLogoUrl;
  final num? totalAmount;
  final bool requiresPrepayment;
  final num? prepaymentAmount;
  final String? qrId;
  final String? qrPayload;
  final DateTime? qrExpiresAt;
  final ActionConfirmation? confirmation;
  final String? conversationId;
  final String? role;
  final String? guestStatus;
  final List<BookingGuest> guests;

  bool get isHost => (role ?? 'host').toLowerCase() != 'guest';
}

class BookingGuest {
  const BookingGuest({
    required this.userId,
    required this.displayName,
    this.photoUrl,
    this.status,
    this.ciervoUserCode,
  });

  final String userId;
  final String displayName;
  final String? photoUrl;
  final String? status;
  final String? ciervoUserCode;
}

class EventBookingOption {
  const EventBookingOption({
    required this.id,
    required this.type,
    required this.name,
    required this.capacity,
    required this.availableQuantity,
    required this.price,
    required this.currency,
    required this.isActive,
    this.startsAt,
    this.endsAt,
  });

  final int id;
  final String type;
  final String name;
  final int capacity;
  final int availableQuantity;
  final num price;
  final String currency;
  final bool isActive;
  final DateTime? startsAt;
  final DateTime? endsAt;
}
