import '../../domain/entities/booking.dart';

enum ReservationCreateStatus { idle, submitting, failure }

enum ReservationCreateNotice { none, created, failed }

class ReservationCreateState {
  const ReservationCreateState({
    this.status = ReservationCreateStatus.idle,
    this.booking,
    this.errorMessage,
    this.notice = ReservationCreateNotice.none,
    this.noticeToken = 0,
    this.refreshToken = 0,
  });

  final ReservationCreateStatus status;
  final Booking? booking;
  final String? errorMessage;
  final ReservationCreateNotice notice;
  final int noticeToken;
  final int refreshToken;

  ReservationCreateState copyWith({
    ReservationCreateStatus? status,
    Booking? booking,
    String? errorMessage,
    bool clearError = false,
    ReservationCreateNotice? notice,
    int? noticeToken,
    int? refreshToken,
  }) {
    return ReservationCreateState(
      status: status ?? this.status,
      booking: booking ?? this.booking,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: notice ?? this.notice,
      noticeToken: noticeToken ?? this.noticeToken,
      refreshToken: refreshToken ?? this.refreshToken,
    );
  }
}
