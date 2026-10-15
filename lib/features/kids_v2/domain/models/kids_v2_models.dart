import 'dart:convert';

typedef Json = Map<String, dynamic>;

Json jsonMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<Json> jsonMaps(Object? value) =>
    value is List ? value.map(jsonMap).toList(growable: false) : const <Json>[];

DateTime utcDate(Object? value) => DateTime.parse(value.toString()).toUtc();
DateTime? utcDateOrNull(Object? value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toUtc();
double number(Object? value) => (value as num?)?.toDouble() ?? 0;
int integer(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
}

class ApiEnvelope<T> {
  const ApiEnvelope({
    required this.status,
    this.value,
    this.message,
    this.errorCode,
  });

  final bool status;
  final T? value;
  final String? message;
  final String? errorCode;

  factory ApiEnvelope.fromJson(Json json, T Function(Object?) decode) =>
      ApiEnvelope(
        status: json['status'] == true,
        value: json['value'] == null ? null : decode(json['value']),
        message: json['msg']?.toString(),
        errorCode: json['errorCode']?.toString(),
      );
}

class ProblemDetailsModel {
  const ProblemDetailsModel({
    this.type,
    this.title,
    this.status,
    this.detail,
    this.instance,
    this.correlationId,
    this.errors = const {},
  });

  final String? type;
  final String? title;
  final int? status;
  final String? detail;
  final String? instance;
  final String? correlationId;
  final Map<String, List<String>> errors;

  factory ProblemDetailsModel.fromJson(Json json) => ProblemDetailsModel(
    type: json['type']?.toString(),
    title: json['title']?.toString(),
    status: (json['status'] as num?)?.toInt(),
    detail: json['detail']?.toString(),
    instance: json['instance']?.toString(),
    correlationId: json['correlationId']?.toString(),
    errors: jsonMap(json['errors']).map(
      (key, value) => MapEntry(
        key,
        value is List
            ? value.map((item) => item.toString()).toList(growable: false)
            : <String>[value.toString()],
      ),
    ),
  );
}

sealed class KidLoginCommand {
  const KidLoginCommand({
    required this.deviceId,
    required this.platform,
    required this.appVersion,
  });

  final String deviceId;
  final String platform;
  final String appVersion;
  Json toJson();
}

class KidPinLoginCommand extends KidLoginCommand {
  const KidPinLoginCommand({
    required this.username,
    required this.pin,
    required super.deviceId,
    required super.platform,
    required super.appVersion,
  });

  final String username;
  final String pin;

  @override
  Json toJson() => {
    'username': username,
    'pin': pin,
    'firebaseIdToken': null,
    'deviceId': deviceId,
    'platform': platform,
    'appVersion': appVersion,
  };
}

class KidFirebaseLoginCommand extends KidLoginCommand {
  const KidFirebaseLoginCommand({
    required this.firebaseIdToken,
    required super.deviceId,
    required super.platform,
    required super.appVersion,
  });

  final String firebaseIdToken;

  @override
  Json toJson() => {
    'username': null,
    'pin': null,
    'firebaseIdToken': firebaseIdToken,
    'deviceId': deviceId,
    'platform': platform,
    'appVersion': appVersion,
  };
}

class KidRefreshCommand {
  const KidRefreshCommand({required this.refreshToken, required this.deviceId});
  final String refreshToken;
  final String deviceId;
  Json toJson() => {'refreshToken': refreshToken, 'deviceId': deviceId};
}

class KidUser {
  const KidUser({
    required this.userId,
    required this.kidId,
    required this.role,
    required this.accountKind,
    required this.name,
    required this.familyId,
    this.photoUrl,
  });

  final int userId;
  final int kidId;
  final int role;
  final String accountKind;
  final String name;
  final String? photoUrl;
  final int familyId;

  factory KidUser.fromJson(Json json) => KidUser(
    userId: integer(json['userId']),
    kidId: integer(json['kidId']),
    role: integer(json['role']),
    accountKind: json['accountKind']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    photoUrl: json['photoUrl']?.toString(),
    familyId: integer(json['familyId']),
  );
}

class KidSession {
  const KidSession({
    required this.accessToken,
    required this.expiresAt,
    required this.refreshToken,
    required this.refreshTokenExpiresAt,
    required this.user,
  });

  final String accessToken;
  final DateTime expiresAt;
  final String refreshToken;
  final DateTime refreshTokenExpiresAt;
  final KidUser user;

  factory KidSession.fromJson(Json json) => KidSession(
    accessToken: json['token']?.toString() ?? '',
    expiresAt: utcDate(json['expiresAt']),
    refreshToken: json['refreshToken']?.toString() ?? '',
    refreshTokenExpiresAt: utcDate(json['refreshTokenExpiresAt']),
    user: KidUser.fromJson(jsonMap(json['user'])),
  );
}

class KidProfile {
  const KidProfile({
    required this.kidId,
    required this.userId,
    required this.name,
    this.photoUrl,
    this.familyId,
    this.username,
  });
  final int kidId;
  final int userId;
  final String name;
  final String? photoUrl;
  final int? familyId;
  final String? username;

  factory KidProfile.fromJson(Json json) => KidProfile(
    kidId: integer(json['kidId'] ?? json['id']),
    userId: integer(json['userId']),
    name: json['name']?.toString() ?? '',
    photoUrl: json['photoUrl']?.toString(),
    familyId: (json['familyId'] as num?)?.toInt(),
    username: json['username']?.toString(),
  );
}

class KidSettings {
  const KidSettings({
    required this.rawSchedule,
    required this.rawLimits,
    required this.categories,
    required this.geofences,
    required this.rawWallet,
  });
  final Json rawSchedule;
  final Json rawLimits;
  final List<Json> categories;
  final List<Json> geofences;
  final Json rawWallet;

  factory KidSettings.fromJson(Json json) => KidSettings(
    rawSchedule: jsonMap(json['schedule']),
    rawLimits: jsonMap(json['limits']),
    categories: jsonMaps(json['categories']),
    geofences: jsonMaps(json['geofences']),
    rawWallet: jsonMap(json['wallet']),
  );
}

class KidsCommerceItem {
  const KidsCommerceItem({
    required this.commerceId,
    required this.name,
    required this.acceptsCiervoPayments,
    required this.requiresReservation,
    this.city,
    this.categoryId,
    this.categoryName,
    this.address,
  });
  final int commerceId;
  final String name;
  final String? city;
  final int? categoryId;
  final String? categoryName;
  final String? address;
  final bool acceptsCiervoPayments;
  final bool requiresReservation;

  factory KidsCommerceItem.fromJson(Json json) => KidsCommerceItem(
    commerceId: integer(
      json['commerceId'] ?? json['businessId'] ?? json['id'],
    ),
    name: json['name']?.toString() ?? json['displayName']?.toString() ?? '',
    city: json['city']?.toString(),
    categoryId: (json['categoryId'] as num?)?.toInt(),
    categoryName: json['categoryName']?.toString(),
    address: json['address']?.toString(),
    acceptsCiervoPayments: json['acceptsCiervoPayments'] == true,
    requiresReservation: json['requiresReservation'] == true,
  );
}

class CommerceQrReadRequest {
  const CommerceQrReadRequest(this.value);
  final String value;
  Json toJson() => {'value': value};
}

class CommerceIdValidateRequest {
  const CommerceIdValidateRequest(this.commerceId);
  final int commerceId;
  Json toJson() => {'commerceId': commerceId};
}

class ReservationPolicy {
  const ReservationPolicy({
    required this.commerceId,
    required this.version,
    required this.acceptanceRequired,
    required this.terms,
  });
  final int commerceId;
  final int version;
  final bool acceptanceRequired;
  final String terms;

  factory ReservationPolicy.fromJson(Json json) => ReservationPolicy(
    commerceId: integer(json['commerceId']),
    version: integer(json['version']),
    acceptanceRequired: json['acceptanceRequired'] == true,
    terms: json['terms']?.toString() ?? '',
  );
}

class KidsRulesValidateRequest {
  const KidsRulesValidateRequest(this.paymentSessionId);
  final String paymentSessionId;
  Json toJson() => {'paymentSessionId': paymentSessionId};
}

class KidsShieldPreviewRequest {
  const KidsShieldPreviewRequest({
    required this.commerceId,
    required this.amount,
    required this.currency,
    required this.latitude,
    required this.longitude,
  });
  final int commerceId;
  final double amount;
  final String currency;
  final double latitude;
  final double longitude;
  Json toJson() => {
    'commerceId': commerceId,
    'amount': amount,
    'currency': currency,
    'latitude': latitude,
    'longitude': longitude,
  };
}

class KidsShieldSecurityStatus {
  const KidsShieldSecurityStatus({
    required this.attempts,
    required this.maxAttempts,
    required this.locked,
    this.status,
    this.reason,
  });

  final int attempts;
  final int maxAttempts;
  final bool locked;
  final String? status;
  final String? reason;

  factory KidsShieldSecurityStatus.fromJson(Json json) =>
      KidsShieldSecurityStatus(
        attempts: integer(json['attempts']),
        maxAttempts: integer(json['maxAttempts']) == 0
            ? 3
            : integer(json['maxAttempts']),
        locked:
            json['locked'] == true ||
            '${json['status'] ?? ''}'.toUpperCase().contains('LOCK'),
        status: json['status']?.toString(),
        reason: json['reason']?.toString() ?? json['uiMessage']?.toString(),
      );
}

class ShieldDecision {
  const ShieldDecision({
    required this.allowed,
    required this.requiresApproval,
    this.canRequestOverride,
    this.ruleMatched,
    this.reason,
    this.displayMessage,
    this.errorCode,
    this.admissionReservation = false,
    this.merchantActive = true,
    this.affiliated = true,
    this.ageAllowed = true,
    this.scheduleAllowed = true,
    this.categoryAllowed = true,
    this.geoAllowed = true,
    this.dailyLimitAvailable = true,
    this.monthlyLimitAvailable = true,
    this.balanceAvailable = true,
    this.kidsAccountActive = true,
    this.lockSecurity = false,
    this.securityAttempts = 0,
    this.securityMaxAttempts = 3,
    this.merchantName,
    this.merchantId,
  });
  final bool allowed;
  final bool requiresApproval;
  final bool? canRequestOverride;
  final String? ruleMatched;
  final String? reason;
  final String? displayMessage;
  final String? errorCode;
  final bool admissionReservation;
  final bool merchantActive;
  final bool affiliated;
  final bool ageAllowed;
  final bool scheduleAllowed;
  final bool categoryAllowed;
  final bool geoAllowed;
  final bool dailyLimitAvailable;
  final bool monthlyLimitAvailable;
  final bool balanceAvailable;
  final bool kidsAccountActive;
  final bool lockSecurity;
  final int securityAttempts;
  final int securityMaxAttempts;
  final String? merchantName;
  final int? merchantId;

  bool get authorized => allowed;
  bool get requiresParentApproval => requiresApproval;
  bool get canRequest => canRequestOverride ?? (allowed && !lockSecurity);
  bool get rejected => !canRequest;
  bool get isCriticalRejection {
    final code = errorCode?.toUpperCase() ?? '';
    return lockSecurity ||
        code == 'AGE_RESTRICTED' ||
        code == 'LOCK_SECURITY' ||
        code.contains('LOCK') ||
        code.contains('AGE') ||
        code.contains('CATEGORY');
  }

  String? get uiMessage {
    final display = displayMessage?.trim();
    if (display != null && display.isNotEmpty) return display;
    return reason;
  }

  factory ShieldDecision.fromJson(Json json) {
    bool flag(String key, {bool fallback = true}) {
      final value = json[key];
      if (value == null) return fallback;
      return value == true;
    }

    final authorized = json['authorized'] == true || json['allowed'] == true;
    return ShieldDecision(
      allowed: authorized,
      requiresApproval:
          json['requiresParentApproval'] == true ||
          json['requiresApproval'] == true,
      canRequestOverride: json.containsKey('canRequest')
          ? json['canRequest'] == true
          : (authorized && json['lockSecurity'] != true),
      ruleMatched: json['ruleMatched']?.toString(),
      reason: json['reason']?.toString() ?? json['uiMessage']?.toString(),
      displayMessage:
          json['uiMessage']?.toString() ?? json['displayMessage']?.toString(),
      errorCode: json['errorCode']?.toString(),
      admissionReservation: json['admissionReservation'] == true,
      merchantActive: flag('merchantActive'),
      affiliated: flag('affiliated'),
      ageAllowed: flag('ageAllowed'),
      scheduleAllowed: flag('scheduleAllowed'),
      categoryAllowed: flag('categoryAllowed'),
      geoAllowed: flag('geoAllowed'),
      dailyLimitAvailable: flag('dailyLimitAvailable'),
      monthlyLimitAvailable: flag('monthlyLimitAvailable'),
      balanceAvailable: flag('balanceAvailable'),
      kidsAccountActive: flag('kidsAccountActive'),
      lockSecurity: json['lockSecurity'] == true,
      securityAttempts: integer(json['securityAttempts']),
      securityMaxAttempts: integer(json['securityMaxAttempts']) == 0
          ? 3
          : integer(json['securityMaxAttempts']),
      merchantName: json['merchantName']?.toString(),
      merchantId: json['merchantId'] == null
          ? null
          : integer(json['merchantId']),
    );
  }
}

class KidSecurityAttemptRequest {
  const KidSecurityAttemptRequest({
    this.attemptType = 'shield_rejection',
    this.resourceId,
    this.restrictive = true,
    this.reasonCode,
  });
  final String attemptType;
  final String? resourceId;
  final bool restrictive;
  final String? reasonCode;
  Json toJson() => {
    'attemptType': attemptType,
    if (resourceId != null) 'resourceId': resourceId,
    'restrictive': restrictive,
    if (reasonCode != null) 'reasonCode': reasonCode,
  };
}

class PayForMeCommand {
  const PayForMeCommand({
    this.payerUserId,
    this.payerCiervoUserCode,
    this.targetUserId,
    this.businessId,
    required this.amount,
    required this.currency,
    this.description,
    this.purpose = 'PayForMe',
    required this.idempotencyKey,
    this.chatConversationId,
    this.chatMessageId,
    this.bookingId,
    this.expiresAt,
    this.latitude,
    this.longitude,
  }) : assert(
         (latitude == null) == (longitude == null),
         'latitude y longitude deben enviarse juntas',
       );
  final int? payerUserId;
  final String? payerCiervoUserCode;
  final int? targetUserId;
  final int? businessId;
  final double amount;
  final String currency;
  final String? description;
  final String purpose;
  final String idempotencyKey;
  final int? chatConversationId;
  final int? chatMessageId;
  final int? bookingId;
  final DateTime? expiresAt;
  final double? latitude;
  final double? longitude;

  Json toJson() => {
    if (payerUserId != null) 'payerUserId': payerUserId,
    if (payerCiervoUserCode != null && payerCiervoUserCode!.trim().isNotEmpty)
      'payerCiervoUserCode': payerCiervoUserCode,
    if (targetUserId != null) 'targetUserId': targetUserId,
    if (businessId != null) 'businessId': businessId,
    'amount': amount,
    'currency': currency,
    if (description != null) 'description': description,
    'purpose': purpose,
    'idempotencyKey': idempotencyKey,
    if (chatConversationId != null) 'chatConversationId': chatConversationId,
    if (chatMessageId != null) 'chatMessageId': chatMessageId,
    if (bookingId != null) 'bookingId': bookingId,
    if (expiresAt != null) 'expiresAt': expiresAt!.toUtc().toIso8601String(),
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
  };
}

enum PaymentRequestStatus {
  pending(1),
  approved(2),
  rejected(3),
  expired(4),
  cancelled(5),
  paid(6),
  failed(7);

  const PaymentRequestStatus(this.value);
  final int value;
  static PaymentRequestStatus? parse(Object? value) {
    final number = (value as num?)?.toInt();
    for (final item in values) {
      if (item.value == number) return item;
    }
    return null;
  }
}

class KidsPaymentAuthorization {
  const KidsPaymentAuthorization({
    this.authorizationId,
    this.status,
    this.expiresAt,
    this.tokenMasked,
    this.qrPayload,
  });

  final int? authorizationId;
  final String? status;
  final DateTime? expiresAt;
  final String? tokenMasked;
  final String? qrPayload;

  factory KidsPaymentAuthorization.fromJson(Json json) =>
      KidsPaymentAuthorization(
        authorizationId: json['authorizationId'] == null
            ? null
            : integer(json['authorizationId']),
        status: json['status']?.toString(),
        expiresAt: utcDateOrNull(json['expiresAt']),
        tokenMasked: json['tokenMasked']?.toString(),
        qrPayload: json['qrPayload']?.toString(),
      );
}

class PaymentRequest {
  const PaymentRequest({
    required this.id,
    required this.requesterUserId,
    required this.payerUserId,
    required this.amount,
    required this.currency,
    required this.purpose,
    required this.statusCode,
    required this.statusKey,
    required this.statusLabel,
    required this.idempotencyKey,
    required this.createdAt,
    this.targetUserId,
    this.businessId,
    this.description,
    this.requesterName,
    this.merchantName,
    this.approverName,
    this.expiresAt,
    this.receipt,
    this.checkoutUrl,
    this.shield,
    this.authorization,
  });
  final int id;
  final int requesterUserId;
  final int payerUserId;
  final int? targetUserId;
  final int? businessId;
  final double amount;
  final String currency;
  final String? description;
  final String purpose;
  final int statusCode;
  final String statusKey;
  final String statusLabel;
  final String? requesterName;
  final String? merchantName;
  final String? approverName;
  final String idempotencyKey;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final Json? receipt;
  final String? checkoutUrl;
  final ShieldDecision? shield;
  final KidsPaymentAuthorization? authorization;
  PaymentRequestStatus? get status => PaymentRequestStatus.parse(statusCode);

  bool get isPendingParent =>
      statusKey.contains('PENDING') || status == PaymentRequestStatus.pending;
  bool get isApproved =>
      statusKey.contains('APPROVED') || status == PaymentRequestStatus.approved;
  bool get isRejected =>
      statusKey.contains('REJECT') || status == PaymentRequestStatus.rejected;

  factory PaymentRequest.fromJson(Json json) {
    final merchant = json['merchant'] is Map
        ? jsonMap(json['merchant'])
        : const <String, dynamic>{};
    return PaymentRequest(
      id: integer(json['id'] ?? json['paymentRequestId']),
      requesterUserId: integer(json['requesterUserId']),
      payerUserId: integer(json['payerUserId']),
      targetUserId: (json['targetUserId'] as num?)?.toInt(),
      businessId: json['businessId'] == null &&
              json['commerceId'] == null &&
              merchant['id'] == null
          ? null
          : integer(
              json['businessId'] ?? json['commerceId'] ?? merchant['id'],
            ),
      amount: number(json['amount']),
      currency: json['currency']?.toString() ?? '',
      description: json['description']?.toString(),
      purpose: json['purpose']?.toString() ?? '',
      statusCode: integer(json['status']),
      statusKey: _paymentStatusKey(json),
      statusLabel: json['statusLabel']?.toString() ?? '',
      requesterName:
          json['requesterName']?.toString() ??
          json['requesterDisplayName']?.toString(),
      merchantName:
          json['merchantName']?.toString() ?? merchant['name']?.toString(),
      approverName:
          json['approverName']?.toString() ??
          json['parentName']?.toString() ??
          json['guardianName']?.toString(),
      idempotencyKey: json['idempotencyKey']?.toString() ?? '',
      createdAt:
          utcDateOrNull(json['createdAt']) ?? DateTime.now().toUtc(),
      expiresAt: utcDateOrNull(json['expiresAt']),
      receipt: json['receipt'] == null ? null : jsonMap(json['receipt']),
      checkoutUrl: json['checkoutUrl']?.toString(),
      shield: json['shield'] == null
          ? null
          : ShieldDecision.fromJson(jsonMap(json['shield'])),
      authorization: json['authorization'] is Map
          ? KidsPaymentAuthorization.fromJson(jsonMap(json['authorization']))
          : null,
    );
  }
}

String _paymentStatusKey(Json json) {
  final raw = json['statusCode'] ?? json['statusLabel'] ?? json['status'];
  final text = '$raw'.trim().toUpperCase();
  if (text.isNotEmpty && !RegExp(r'^\d+$').hasMatch(text)) {
    return text;
  }
  return switch (integer(json['status'])) {
    1 => 'PENDING_PARENT',
    2 => 'PARENT_APPROVED',
    3 => 'PARENT_REJECTED',
    4 => 'EXPIRED',
    5 => 'CANCELLED',
    6 => 'PAID',
    7 => 'FAILED',
    _ => text.isEmpty ? 'UNKNOWN' : text,
  };
}

class KidsQrScanRequest {
  const KidsQrScanRequest({
    required this.kidId,
    required this.deviceId,
    required this.merchantQr,
    required this.amount,
    this.latitude,
    this.longitude,
  });
  final int kidId;
  final String deviceId;
  final String merchantQr;
  final double amount;
  final double? latitude;
  final double? longitude;
  Json toJson() => {
    'kidId': kidId,
    'deviceId': deviceId,
    'merchantQr': merchantQr,
    'amount': amount,
    'latitude': latitude,
    'longitude': longitude,
  };
}

class KidsQrScanResponse {
  const KidsQrScanResponse({
    required this.paymentSessionId,
    required this.merchant,
    required this.amount,
    required this.currency,
    required this.approvalRequired,
    required this.status,
    this.ruleMatched,
    this.reason,
    this.approvalId,
  });
  final String paymentSessionId;
  final Json merchant;
  final double amount;
  final String currency;
  final bool approvalRequired;
  final int status;
  final String? ruleMatched;
  final String? reason;
  final int? approvalId;

  factory KidsQrScanResponse.fromJson(Json json) => KidsQrScanResponse(
    paymentSessionId: json['paymentSessionId']?.toString() ?? '',
    merchant: jsonMap(json['merchant']),
    amount: number(json['amount']),
    currency: json['currency']?.toString() ?? '',
    approvalRequired: json['approvalRequired'] == true,
    status: integer(json['status']),
    ruleMatched: json['ruleMatched']?.toString(),
    reason: json['reason']?.toString(),
    approvalId: (json['approvalId'] as num?)?.toInt(),
  );
}

class KidsQrConfirmRequest {
  const KidsQrConfirmRequest({
    required this.paymentSessionId,
    this.paymentMethod = 'CIERVO_BALANCE',
    this.pin,
    required this.idempotencyKey,
  });
  final String paymentSessionId;
  final String paymentMethod;
  final String? pin;
  final String idempotencyKey;
  Json toJson() => {
    'paymentSessionId': paymentSessionId,
    'paymentMethod': paymentMethod,
    'pin': pin,
    'idempotencyKey': idempotencyKey,
  };
}

class KidsQrConfirmResponse {
  const KidsQrConfirmResponse({
    required this.paymentSessionId,
    required this.status,
    this.statusKey = '',
    this.childBusinessPaymentId,
    this.receipt,
  });
  final String paymentSessionId;
  final int status;
  final String statusKey;
  final int? childBusinessPaymentId;
  final Json? receipt;

  factory KidsQrConfirmResponse.fromJson(Json json) => KidsQrConfirmResponse(
    paymentSessionId: json['paymentSessionId']?.toString() ?? '',
    status: integer(json['status']),
    statusKey: json['status']?.toString() ?? '',
    childBusinessPaymentId: (json['childBusinessPaymentId'] as num?)?.toInt(),
    receipt: json['receipt'] == null ? null : jsonMap(json['receipt']),
  );
}

class KidsPaymentStatusSnapshot {
  const KidsPaymentStatusSnapshot({
    required this.paymentSessionId,
    required this.status,
    required this.statusLabel,
    required this.terminal,
    this.approved,
    this.reason,
  });

  final String paymentSessionId;
  final int status;
  final String statusLabel;
  final bool terminal;
  final bool? approved;
  final String? reason;

  bool get rejected {
    final normalized = statusLabel.toLowerCase();
    return approved == false ||
        status == 3 ||
        normalized.contains('reject') ||
        normalized.contains('rechaz');
  }

  factory KidsPaymentStatusSnapshot.fromJson(Json json) {
    final status = integer(
      json['status'] ?? json['paymentStatus'] ?? json['approvalStatus'],
    );
    final label =
        json['statusLabel']?.toString() ??
        json['state']?.toString() ??
        json['approvalStatusLabel']?.toString() ??
        '';
    final normalized = label.toLowerCase();
    final inferredTerminal =
        const {3, 4, 5, 6, 7}.contains(status) ||
        normalized.contains('approved') ||
        normalized.contains('aprob') ||
        normalized.contains('reject') ||
        normalized.contains('rechaz') ||
        normalized.contains('paid') ||
        normalized.contains('pagad') ||
        normalized.contains('failed') ||
        normalized.contains('fall') ||
        normalized.contains('expired') ||
        normalized.contains('expir') ||
        normalized.contains('cancel');
    return KidsPaymentStatusSnapshot(
      paymentSessionId: json['paymentSessionId']?.toString() ?? '',
      status: status,
      statusLabel: label.isEmpty ? 'Estado $status' : label,
      terminal: json['terminal'] == true || inferredTerminal,
      approved: json['approved'] is bool ? json['approved'] as bool : null,
      reason: json['reason']?.toString() ?? json['message']?.toString(),
    );
  }
}

class KidNfcStatus {
  const KidNfcStatus({required this.enabled, this.physicalCardId, this.status});
  final bool enabled;
  final String? physicalCardId;
  final String? status;

  factory KidNfcStatus.fromJson(Json json) => KidNfcStatus(
    enabled: json['enabled'] == true,
    physicalCardId: json['physicalCardId']?.toString(),
    status: json['status']?.toString(),
  );
}

class KidsRealtimeEvent {
  const KidsRealtimeEvent({
    required this.cursor,
    required this.type,
    required this.createdAt,
    this.payloadJson,
  });
  final int cursor;
  final String type;
  final String? payloadJson;
  final DateTime createdAt;

  Json? get payload {
    if (payloadJson == null) return null;
    try {
      return jsonMap(jsonDecode(payloadJson!));
    } on FormatException {
      return null;
    }
  }

  factory KidsRealtimeEvent.fromJson(Json json) => KidsRealtimeEvent(
    cursor: integer(json['cursor'] ?? json['id']),
    type: json['type']?.toString() ?? '',
    payloadJson: json['payloadJson']?.toString(),
    createdAt: utcDate(json['createdAt']),
  );
}

class KidsRealtimeEventPage {
  const KidsRealtimeEventPage({
    required this.nextCursor,
    required this.hasMore,
    required this.items,
  });
  final int nextCursor;
  final bool hasMore;
  final List<KidsRealtimeEvent> items;

  factory KidsRealtimeEventPage.fromJson(Json json) => KidsRealtimeEventPage(
    nextCursor: integer(json['nextCursor']),
    hasMore: json['hasMore'] == true,
    items: jsonMaps(
      json['items'],
    ).map(KidsRealtimeEvent.fromJson).toList(growable: false),
  );
}
