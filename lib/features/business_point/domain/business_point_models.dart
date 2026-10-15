class BusinessPointClub {
  const BusinessPointClub({required this.id, required this.name});

  final int id;
  final String name;
}

class PointTerminal {
  const PointTerminal({
    required this.terminalId,
    required this.operatingMode,
    required this.canCharge,
    this.posId,
    this.storeId,
    this.externalPosId,
    this.lastSyncedAt,
  });

  final String terminalId;
  final String operatingMode;
  final bool canCharge;
  final int? posId;
  final String? storeId;
  final String? externalPosId;
  final DateTime? lastSyncedAt;

  String get label {
    final extra = externalPosId?.trim();
    if (extra != null && extra.isNotEmpty) return '$extra · $terminalId';
    return terminalId;
  }
}

class PointTerminalList {
  const PointTerminalList({
    required this.countryCode,
    required this.currency,
    required this.terminals,
    this.syncedAt,
  });

  final String countryCode;
  final String currency;
  final DateTime? syncedAt;
  final List<PointTerminal> terminals;

  List<PointTerminal> get chargeable =>
      terminals.where((item) => item.canCharge).toList();
}

class PointOrder {
  const PointOrder({
    required this.id,
    required this.paymentIntentId,
    required this.businessId,
    required this.terminalId,
    required this.amount,
    required this.currency,
    required this.status,
    required this.externalReference,
    this.mercadoPagoOrderId,
    this.mercadoPagoPaymentId,
    this.countryCode,
    this.statusDetail,
    this.paymentIntentStatus,
    this.description,
    this.createdAt,
    this.processedAt,
  });

  final int id;
  final int paymentIntentId;
  final int businessId;
  final String terminalId;
  final double amount;
  final String currency;
  final String status;
  final String externalReference;
  final String? mercadoPagoOrderId;
  final String? mercadoPagoPaymentId;
  final String? countryCode;
  final String? statusDetail;
  final String? paymentIntentStatus;
  final String? description;
  final DateTime? createdAt;
  final DateTime? processedAt;

  String get normalized => status.trim().toLowerCase();

  bool get isProcessed => normalized == 'processed';

  bool get isCanceled => normalized == 'canceled' || normalized == 'cancelled';

  bool get isExpired => normalized == 'expired';

  bool get isFailed => normalized == 'failed';

  bool get isAtTerminal =>
      normalized == 'at_terminal' || normalized == 'action_required';

  bool get isCreated => normalized == 'created';

  bool get isTerminalState =>
      isProcessed || isCanceled || isExpired || isFailed;

  bool get canCancelFromApp => isCreated;

  String get statusLabel => switch (normalized) {
    'created' => 'En el datáfono',
    'at_terminal' || 'action_required' => 'Cliente pagando en el Point',
    'processed' => 'Cobrado',
    'canceled' || 'cancelled' => 'Cancelado',
    'expired' => 'Expiró',
    'failed' => 'Falló',
    _ => status,
  };
}
