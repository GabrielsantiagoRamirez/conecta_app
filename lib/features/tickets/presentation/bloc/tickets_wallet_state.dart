import '../../domain/models/ticket_models.dart';

enum TicketsWalletStatus {
  initial,
  loading,
  loaded,
  empty,
  failure,
  submitting,
}

enum TicketsWalletAction {
  none,
  cancelled,
  refunded,
  gifted,
  accepted,
  rejected,
  failed,
}

class TicketsWalletState {
  const TicketsWalletState({
    this.status = TicketsWalletStatus.initial,
    this.active = const [],
    this.history = const [],
    this.ticket,
    this.errorMessage,
    this.action = TicketsWalletAction.none,
    this.actionMessage,
    this.actionToken = 0,
  });

  final TicketsWalletStatus status;
  final List<WalletTicket> active;
  final List<WalletTicket> history;
  final WalletTicket? ticket;
  final String? errorMessage;
  final TicketsWalletAction action;
  final String? actionMessage;
  final int actionToken;

  TicketsWalletState copyWith({
    TicketsWalletStatus? status,
    List<WalletTicket>? active,
    List<WalletTicket>? history,
    WalletTicket? ticket,
    String? errorMessage,
    bool clearError = false,
    TicketsWalletAction? action,
    String? actionMessage,
    bool clearActionMessage = false,
    int? actionToken,
  }) {
    return TicketsWalletState(
      status: status ?? this.status,
      active: active ?? this.active,
      history: history ?? this.history,
      ticket: ticket ?? this.ticket,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      action: action ?? this.action,
      actionMessage: clearActionMessage
          ? null
          : actionMessage ?? this.actionMessage,
      actionToken: actionToken ?? this.actionToken,
    );
  }
}
