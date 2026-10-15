import '../../domain/models/ticket_models.dart';

enum TicketsDetailStatus { initial, loading, loaded, failure, submitting }

enum TicketsDetailNext { none, seats, checkout }

class TicketsDetailState {
  const TicketsDetailState({
    this.status = TicketsDetailStatus.initial,
    this.detail,
    this.errorMessage,
    this.next = TicketsDetailNext.none,
    this.nextToken = 0,
  });

  final TicketsDetailStatus status;
  final TicketEventDetail? detail;
  final String? errorMessage;
  final TicketsDetailNext next;
  final int nextToken;

  TicketsDetailState copyWith({
    TicketsDetailStatus? status,
    TicketEventDetail? detail,
    String? errorMessage,
    bool clearError = false,
    TicketsDetailNext? next,
    int? nextToken,
  }) {
    return TicketsDetailState(
      status: status ?? this.status,
      detail: detail ?? this.detail,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      next: next ?? this.next,
      nextToken: nextToken ?? this.nextToken,
    );
  }
}
