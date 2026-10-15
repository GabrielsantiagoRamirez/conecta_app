import '../../domain/business_point_models.dart';

enum BusinessPointStatus { initial, loading, ready, failure }

class BusinessPointState {
  const BusinessPointState({
    this.status = BusinessPointStatus.initial,
    this.clubs = const [],
    this.businessId,
    this.terminals,
    this.terminal,
    this.order,
    this.printTicket = true,
    this.charging = false,
    this.errorMessage,
  });

  final BusinessPointStatus status;
  final List<BusinessPointClub> clubs;
  final int? businessId;
  final PointTerminalList? terminals;
  final PointTerminal? terminal;
  final PointOrder? order;
  final bool printTicket;
  final bool charging;
  final String? errorMessage;

  bool get loading =>
      status == BusinessPointStatus.initial ||
      status == BusinessPointStatus.loading;

  BusinessPointState copyWith({
    BusinessPointStatus? status,
    List<BusinessPointClub>? clubs,
    int? businessId,
    bool clearBusiness = false,
    PointTerminalList? terminals,
    bool clearTerminals = false,
    PointTerminal? terminal,
    bool clearTerminal = false,
    PointOrder? order,
    bool clearOrder = false,
    bool? printTicket,
    bool? charging,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BusinessPointState(
      status: status ?? this.status,
      clubs: clubs ?? this.clubs,
      businessId: clearBusiness ? null : businessId ?? this.businessId,
      terminals: clearTerminals ? null : terminals ?? this.terminals,
      terminal: clearTerminal ? null : terminal ?? this.terminal,
      order: clearOrder ? null : order ?? this.order,
      printTicket: printTicket ?? this.printTicket,
      charging: charging ?? this.charging,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}
