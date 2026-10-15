import '../../domain/models/ticket_models.dart';

enum TicketsCheckoutStatus { initial, loading, loaded, failure, submitting }

class TicketsCheckoutState {
  const TicketsCheckoutState({
    this.status = TicketsCheckoutStatus.initial,
    this.detail,
    this.errorMessage,
    this.paidTicketId,
    this.payToken = 0,
  });

  final TicketsCheckoutStatus status;
  final TicketEventDetail? detail;
  final String? errorMessage;
  final String? paidTicketId;
  final int payToken;

  TicketsCheckoutState copyWith({
    TicketsCheckoutStatus? status,
    TicketEventDetail? detail,
    String? errorMessage,
    bool clearError = false,
    String? paidTicketId,
    int? payToken,
  }) {
    return TicketsCheckoutState(
      status: status ?? this.status,
      detail: detail ?? this.detail,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      paidTicketId: paidTicketId ?? this.paidTicketId,
      payToken: payToken ?? this.payToken,
    );
  }
}
