import '../../../payments/domain/entities/payment_intent.dart';

enum ReservationPrepaymentStatus {
  initial,
  loading,
  loaded,
  failure,
  submitting,
}

class ReservationPrepaymentState {
  const ReservationPrepaymentState({
    this.status = ReservationPrepaymentStatus.initial,
    this.intent,
    this.errorMessage,
    this.openCheckoutToken = 0,
    this.approvedToken = 0,
  });

  final ReservationPrepaymentStatus status;
  final PaymentIntent? intent;
  final String? errorMessage;
  final int openCheckoutToken;
  final int approvedToken;

  bool get busy =>
      status == ReservationPrepaymentStatus.loading ||
      status == ReservationPrepaymentStatus.submitting;

  ReservationPrepaymentState copyWith({
    ReservationPrepaymentStatus? status,
    PaymentIntent? intent,
    String? errorMessage,
    bool clearError = false,
    int? openCheckoutToken,
    int? approvedToken,
  }) {
    return ReservationPrepaymentState(
      status: status ?? this.status,
      intent: intent ?? this.intent,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      openCheckoutToken: openCheckoutToken ?? this.openCheckoutToken,
      approvedToken: approvedToken ?? this.approvedToken,
    );
  }
}
