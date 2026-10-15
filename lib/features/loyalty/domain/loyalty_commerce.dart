class LoyaltyBusinessBalance {
  const LoyaltyBusinessBalance({
    required this.businessId,
    required this.businessName,
    required this.cashbackAvailable,
    required this.cashbackExpiringSoon,
    required this.merchantPoints,
    required this.tier,
  });

  final int businessId;
  final String businessName;
  final num cashbackAvailable;
  final num cashbackExpiringSoon;
  final int merchantPoints;
  final String tier;

  factory LoyaltyBusinessBalance.fromJson(Map<String, dynamic> json) =>
      LoyaltyBusinessBalance(
        businessId: _int(json['businessId']),
        businessName: '${json['businessName'] ?? 'Comercio'}',
        cashbackAvailable: _num(json['cashbackAvailable']),
        cashbackExpiringSoon: _num(json['cashbackExpiringSoon']),
        merchantPoints: _int(json['merchantPoints']),
        tier: '${json['tier'] ?? ''}',
      );
}

class LoyaltyRedemption {
  const LoyaltyRedemption({
    required this.id,
    required this.rewardName,
    required this.points,
    required this.code,
    required this.status,
    this.createdAt,
  });

  final int id;
  final String rewardName;
  final int points;
  final String code;
  final String status;
  final DateTime? createdAt;

  factory LoyaltyRedemption.fromJson(Map<String, dynamic> json) =>
      LoyaltyRedemption(
        id: _int(json['id']),
        rewardName: '${json['rewardName'] ?? 'Premio'}',
        points: _int(json['points']),
        code: '${json['code'] ?? ''}',
        status: '${json['status'] ?? ''}',
        createdAt: _date(json['createdAt']),
      );
}

class LoyaltyWallet {
  const LoyaltyWallet({
    required this.currency,
    required this.cashbackAvailable,
    required this.cashbackExpiringSoon,
    required this.ciervoBonusAvailable,
    required this.merchantPoints,
    required this.ciervoPoints,
    required this.tier,
    required this.rewardsReady,
    required this.businesses,
    required this.redemptions,
  });

  final String currency;
  final num cashbackAvailable;
  final num cashbackExpiringSoon;
  final num ciervoBonusAvailable;
  final int merchantPoints;
  final int ciervoPoints;
  final String tier;
  final int rewardsReady;
  final List<LoyaltyBusinessBalance> businesses;
  final List<LoyaltyRedemption> redemptions;

  factory LoyaltyWallet.fromJson(Map<String, dynamic> json) => LoyaltyWallet(
    currency: '${json['currency'] ?? 'COP'}',
    cashbackAvailable: _num(json['cashbackAvailable']),
    cashbackExpiringSoon: _num(json['cashbackExpiringSoon']),
    ciervoBonusAvailable: _num(json['ciervoBonusAvailable']),
    merchantPoints: _int(json['merchantPoints']),
    ciervoPoints: _int(json['ciervoPoints']),
    tier: '${json['tier'] ?? ''}',
    rewardsReady: _int(json['rewardsReady']),
    businesses: _list(json['businesses'], LoyaltyBusinessBalance.fromJson),
    redemptions: _list(json['redemptions'], LoyaltyRedemption.fromJson),
  );
}

class LoyaltyOffer {
  const LoyaltyOffer({
    required this.kind,
    required this.campaignId,
    required this.businessId,
    required this.businessName,
    required this.imageUrl,
    required this.title,
    required this.benefitLabel,
    required this.fundedBy,
    required this.branchLabel,
    required this.branchIds,
    required this.scheduleLabel,
    required this.paymentConditionLabel,
    required this.paymentMethodCodes,
    required this.minPurchase,
    required this.maxCashbackPerPurchase,
    required this.restrictions,
    required this.currency,
    required this.status,
    required this.version,
    this.startsAt,
    this.endsAt,
  });

  final String kind;
  final int? campaignId;
  final int businessId;
  final String businessName;
  final String imageUrl;
  final String title;
  final String benefitLabel;
  final String fundedBy;
  final String branchLabel;
  final List<int> branchIds;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String scheduleLabel;
  final String paymentConditionLabel;
  final List<String> paymentMethodCodes;
  final num minPurchase;
  final num maxCashbackPerPurchase;
  final String restrictions;
  final String currency;
  final String status;
  final int version;

  bool get isScheduled => status.toLowerCase() == 'scheduled';

  factory LoyaltyOffer.fromJson(Map<String, dynamic> json) => LoyaltyOffer(
    kind: '${json['kind'] ?? ''}',
    campaignId: _optionalInt(json['campaignId']),
    businessId: _int(json['businessId']),
    businessName: '${json['businessName'] ?? ''}',
    imageUrl: '${json['imageUrl'] ?? ''}',
    title: '${json['title'] ?? ''}',
    benefitLabel: '${json['benefitLabel'] ?? ''}',
    fundedBy: '${json['fundedBy'] ?? ''}',
    branchLabel: '${json['branchLabel'] ?? ''}',
    branchIds: _intList(json['branchIds']),
    startsAt: _date(json['startsAt']),
    endsAt: _date(json['endsAt']),
    scheduleLabel: '${json['scheduleLabel'] ?? ''}',
    paymentConditionLabel: '${json['paymentConditionLabel'] ?? ''}',
    paymentMethodCodes: _stringList(json['paymentMethodCodes']),
    minPurchase: _num(json['minPurchase']),
    maxCashbackPerPurchase: _num(json['maxCashbackPerPurchase']),
    restrictions: '${json['restrictions'] ?? ''}',
    currency: '${json['currency'] ?? 'COP'}',
    status: '${json['status'] ?? ''}',
    version: _int(json['version']),
  );
}

class LoyaltyCatalogVersion {
  const LoyaltyCatalogVersion({
    required this.catalogVersion,
    required this.platformCatalogVersion,
  });

  final int catalogVersion;
  final int platformCatalogVersion;

  factory LoyaltyCatalogVersion.fromJson(Map<String, dynamic> json) =>
      LoyaltyCatalogVersion(
        catalogVersion: _int(json['catalogVersion']),
        platformCatalogVersion: _int(json['platformCatalogVersion']),
      );
}

class LoyaltyCashbackToken {
  const LoyaltyCashbackToken({required this.token, this.expiresAt});

  final String token;
  final DateTime? expiresAt;

  factory LoyaltyCashbackToken.fromJson(Map<String, dynamic> json) =>
      LoyaltyCashbackToken(
        token: '${json['token'] ?? ''}',
        expiresAt: _date(json['expiresAt']),
      );
}

class LoyaltyCommitResult {
  const LoyaltyCommitResult({
    required this.cashbackGranted,
    required this.pointsGranted,
    required this.ciervoPointsGranted,
    required this.ciervoBonusGranted,
    required this.applied,
    this.rejectReason,
    this.rejectMessage,
  });

  final num cashbackGranted;
  final int pointsGranted;
  final int ciervoPointsGranted;
  final num ciervoBonusGranted;
  final List<String> applied;
  final String? rejectReason;
  final String? rejectMessage;

  factory LoyaltyCommitResult.fromJson(Map<String, dynamic> json) =>
      LoyaltyCommitResult(
        cashbackGranted: _num(json['cashbackGranted']),
        pointsGranted: _int(json['pointsGranted']),
        ciervoPointsGranted: _int(json['ciervoPointsGranted']),
        ciervoBonusGranted: _num(json['ciervoBonusGranted']),
        applied: _stringList(json['applied']),
        rejectReason: _text(json['rejectReason']),
        rejectMessage: _text(json['rejectMessage']),
      );
}

class LoyaltyQuoteResult {
  const LoyaltyQuoteResult({required this.summary});

  final String summary;

  factory LoyaltyQuoteResult.fromJson(Map<String, dynamic> json) {
    final cashback = _num(
      json['cashback'] ?? json['estimatedCashback'] ?? json['cashbackGranted'],
    );
    final points = _int(json['points'] ?? json['estimatedPoints']);
    final label = _text(json['benefitLabel'] ?? json['summary']);
    if (label != null) return LoyaltyQuoteResult(summary: label);
    final parts = <String>[
      if (cashback > 0) 'Cashback estimado: $cashback',
      if (points > 0) 'Puntos estimados: $points',
    ];
    return LoyaltyQuoteResult(
      summary: parts.isEmpty
          ? 'Esta compra no genera beneficio con ese medio de pago.'
          : parts.join(' · '),
    );
  }
}

class LoyaltyReward {
  const LoyaltyReward({
    required this.id,
    required this.name,
    required this.points,
    required this.description,
  });

  final int id;
  final String name;
  final int points;
  final String description;

  factory LoyaltyReward.fromJson(Map<String, dynamic> json) => LoyaltyReward(
    id: _int(json['id'] ?? json['rewardId']),
    name: '${json['name'] ?? json['rewardName'] ?? 'Premio'}',
    points: _int(json['points'] ?? json['cost']),
    description: '${json['description'] ?? ''}',
  );
}

class LoyaltyRedeemResult {
  const LoyaltyRedeemResult({required this.code, required this.status});

  final String code;
  final String status;

  factory LoyaltyRedeemResult.fromJson(Map<String, dynamic> json) =>
      LoyaltyRedeemResult(
        code: '${json['code'] ?? ''}',
        status: '${json['status'] ?? ''}',
      );
}

class LoyaltyMission {
  const LoyaltyMission({
    required this.name,
    required this.description,
    required this.kind,
    required this.target,
    required this.progress,
    required this.completed,
    required this.rewardBucket,
    required this.rewardAmount,
    required this.periodKey,
  });

  final String name;
  final String description;
  final String kind;
  final num target;
  final num progress;
  final bool completed;
  final String rewardBucket;
  final num rewardAmount;
  final String periodKey;

  double get fraction {
    if (target <= 0) return completed ? 1 : 0;
    final value = progress / target;
    if (value < 0) return 0;
    if (value > 1) return 1;
    return value.toDouble();
  }

  factory LoyaltyMission.fromJson(Map<String, dynamic> json) => LoyaltyMission(
    name: '${json['name'] ?? 'Misión'}',
    description: '${json['description'] ?? ''}',
    kind: '${json['kind'] ?? ''}',
    target: _num(json['target']),
    progress: _num(json['progress']),
    completed: json['completed'] == true,
    rewardBucket: '${json['rewardBucket'] ?? ''}',
    rewardAmount: _num(json['rewardAmount']),
    periodKey: '${json['periodKey'] ?? ''}',
  );
}

class LoyaltyHistoryEntry {
  const LoyaltyHistoryEntry({
    required this.purchaseAmount,
    required this.cashbackGranted,
    required this.cashbackUsed,
    required this.pointsGranted,
    required this.branchName,
    required this.status,
  });

  final num purchaseAmount;
  final num cashbackGranted;
  final num cashbackUsed;
  final int pointsGranted;
  final String branchName;
  final String status;

  factory LoyaltyHistoryEntry.fromJson(Map<String, dynamic> json) =>
      LoyaltyHistoryEntry(
        purchaseAmount: _num(json['purchaseAmount']),
        cashbackGranted: _num(json['cashbackGranted']),
        cashbackUsed: _num(json['cashbackUsed']),
        pointsGranted: _int(json['pointsGranted']),
        branchName: '${json['branchName'] ?? 'Comercio'}',
        status: '${json['status'] ?? ''}',
      );
}

class LoyaltyCampaignChanged {
  const LoyaltyCampaignChanged({
    required this.businessId,
    required this.campaignId,
    required this.catalogVersion,
    required this.status,
  });

  final int businessId;
  final int campaignId;
  final int catalogVersion;
  final String status;
}

class LoyaltyOfferContext {
  int? campaignId;
  int? businessId;

  void remember(LoyaltyOffer offer) {
    campaignId = offer.campaignId;
    businessId = offer.businessId;
  }
}

final loyaltyOfferContext = LoyaltyOfferContext();

int _int(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
}

int? _optionalInt(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

num _num(Object? value) {
  if (value is num) return value;
  return num.tryParse('$value') ?? 0;
}

DateTime? _date(Object? value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

String? _text(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

List<T> _list<T>(Object? value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((item) => parse(Map<String, dynamic>.from(item)))
      .toList();
}

List<int> _intList(Object? value) {
  if (value is! List) return const [];
  return value.map(_int).toList();
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return value.map((item) => item.toString()).toList();
}
