import '../../domain/models/ticket_models.dart';

enum TicketsSeatsStatus { initial, loading, loaded, empty, failure, submitting }

class TicketsSeatsState {
  const TicketsSeatsState({
    this.status = TicketsSeatsStatus.initial,
    this.seats = const [],
    this.errorMessage,
    this.holdId,
    this.reserveToken = 0,
  });

  final TicketsSeatsStatus status;
  final List<TicketSeat> seats;
  final String? errorMessage;
  final String? holdId;
  final int reserveToken;

  TicketsSeatsState copyWith({
    TicketsSeatsStatus? status,
    List<TicketSeat>? seats,
    String? errorMessage,
    bool clearError = false,
    String? holdId,
    bool clearHold = false,
    int? reserveToken,
  }) {
    return TicketsSeatsState(
      status: status ?? this.status,
      seats: seats ?? this.seats,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      holdId: clearHold ? null : holdId ?? this.holdId,
      reserveToken: reserveToken ?? this.reserveToken,
    );
  }
}
