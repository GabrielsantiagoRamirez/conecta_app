class CiervoAiStatus {
  const CiervoAiStatus({
    required this.showEntry,
    required this.teaser,
    required this.hasAccess,
    required this.priceUsd,
    required this.localAmount,
    required this.localCurrency,
    required this.dailyTokenLimit,
    required this.tokensUsedToday,
    required this.tokensRemainingToday,
    this.periodEndsAt,
  });

  factory CiervoAiStatus.fromJson(Map<String, dynamic> json) {
    return CiervoAiStatus(
      showEntry: json['showEntry'] != false,
      teaser: '${json['teaser'] ?? ''}'.trim().isEmpty
          ? 'Ciervo AI organiza finanzas, comercio y movilidad. Explóralo y actívalo con Mercado Pago.'
          : '${json['teaser']}'.trim(),
      hasAccess: json['hasAccess'] == true,
      periodEndsAt: DateTime.tryParse('${json['periodEndsAt'] ?? ''}'),
      priceUsd: _num(json['priceUsd']) ?? 10,
      localAmount: _num(json['localAmount']) ?? 0,
      localCurrency: '${json['localCurrency'] ?? 'COP'}',
      dailyTokenLimit: _int(json['dailyTokenLimit']) ?? 10000,
      tokensUsedToday: _int(json['tokensUsedToday']) ?? 0,
      tokensRemainingToday: _int(json['tokensRemainingToday']) ?? 0,
    );
  }

  final bool showEntry;
  final String teaser;
  final bool hasAccess;
  final DateTime? periodEndsAt;
  final num priceUsd;
  final num localAmount;
  final String localCurrency;
  final int dailyTokenLimit;
  final int tokensUsedToday;
  final int tokensRemainingToday;

  CiervoAiStatus copyWith({
    bool? hasAccess,
    int? tokensRemainingToday,
  }) => CiervoAiStatus(
    showEntry: showEntry,
    teaser: teaser,
    hasAccess: hasAccess ?? this.hasAccess,
    periodEndsAt: periodEndsAt,
    priceUsd: priceUsd,
    localAmount: localAmount,
    localCurrency: localCurrency,
    dailyTokenLimit: dailyTokenLimit,
    tokensUsedToday: tokensUsedToday,
    tokensRemainingToday: tokensRemainingToday ?? this.tokensRemainingToday,
  );
}

class CiervoAiCheckout {
  const CiervoAiCheckout({
    required this.checkoutUrl,
    this.paymentIntentId,
    this.amount,
    this.currency,
    this.priceUsd,
  });

  factory CiervoAiCheckout.fromJson(Map<String, dynamic> json) {
    return CiervoAiCheckout(
      checkoutUrl: '${json['checkoutUrl'] ?? ''}'.trim(),
      paymentIntentId: json['paymentIntentId']?.toString(),
      amount: _num(json['amount']),
      currency: json['currency']?.toString(),
      priceUsd: _num(json['priceUsd']),
    );
  }

  final String checkoutUrl;
  final String? paymentIntentId;
  final num? amount;
  final String? currency;
  final num? priceUsd;
}

class CiervoAiChatReply {
  const CiervoAiChatReply({
    required this.reply,
    required this.requiresUserConfirmation,
    required this.tokensRemainingToday,
    this.agent = 'core',
    this.proposedActions = const [],
  });

  factory CiervoAiChatReply.fromJson(Map<String, dynamic> json) {
    final actions = json['proposedActions'] ?? json['ProposedActions'];
    return CiervoAiChatReply(
      reply: '${json['reply'] ?? ''}'.trim(),
      requiresUserConfirmation: json['requiresUserConfirmation'] != false,
      tokensRemainingToday: _int(json['tokensRemainingToday']) ?? 0,
      agent: '${json['agent'] ?? 'core'}',
      proposedActions: actions is List
          ? actions.map((item) => '$item'.trim()).where((item) => item.isNotEmpty).toList()
          : const [],
    );
  }

  final String reply;
  final bool requiresUserConfirmation;
  final int tokensRemainingToday;
  final String agent;
  final List<String> proposedActions;
}

class CiervoAiMessage {
  const CiervoAiMessage({
    required this.text,
    required this.isMine,
    this.actions = const [],
  });

  final String text;
  final bool isMine;
  final List<String> actions;
}

int? _int(dynamic value) =>
    value is int ? value : int.tryParse('$value');

num? _num(dynamic value) => value is num ? value : num.tryParse('$value');
