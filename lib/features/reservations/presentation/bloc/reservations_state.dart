import '../../domain/entities/booking.dart';

enum ReservationsStatus { initial, loading, loaded, empty, failure, submitting }

enum ReservationsNotice {
  none,
  invited,
  accepted,
  rejected,
  failed,
  lookupFound,
  lookupFailed,
}

class ReservationsState {
  const ReservationsState({
    this.status = ReservationsStatus.initial,
    this.bookings = const [],
    this.errorMessage,
    this.busyBookingId,
    this.notice = ReservationsNotice.none,
    this.noticeMessage,
    this.noticeToken = 0,
    this.lookupBooking,
  });

  final ReservationsStatus status;
  final List<Booking> bookings;
  final String? errorMessage;
  final int? busyBookingId;
  final ReservationsNotice notice;
  final String? noticeMessage;
  final int noticeToken;
  final Booking? lookupBooking;

  ReservationsState copyWith({
    ReservationsStatus? status,
    List<Booking>? bookings,
    String? errorMessage,
    bool clearError = false,
    int? busyBookingId,
    bool clearBusy = false,
    ReservationsNotice? notice,
    String? noticeMessage,
    bool clearNoticeMessage = false,
    int? noticeToken,
    Booking? lookupBooking,
    bool clearLookup = false,
  }) {
    return ReservationsState(
      status: status ?? this.status,
      bookings: bookings ?? this.bookings,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      busyBookingId: clearBusy ? null : busyBookingId ?? this.busyBookingId,
      notice: notice ?? this.notice,
      noticeMessage: clearNoticeMessage
          ? null
          : noticeMessage ?? this.noticeMessage,
      noticeToken: noticeToken ?? this.noticeToken,
      lookupBooking: clearLookup ? null : lookupBooking ?? this.lookupBooking,
    );
  }
}
