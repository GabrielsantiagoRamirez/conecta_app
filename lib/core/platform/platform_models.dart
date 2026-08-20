class PlatformIdentity {
  const PlatformIdentity({
    required this.userId,
    required this.accountKind,
    required this.isKid,
    required this.isPrimaryGuardian,
    this.ciervoUserCode,
    this.username,
    this.roleId,
    this.countryCode,
    this.permissions = const [],
  });

  final int userId;
  final String? ciervoUserCode;
  final String? username;
  final String accountKind;
  final int? roleId;
  final String? countryCode;
  final bool isKid;
  final bool isPrimaryGuardian;
  final List<String> permissions;

  bool get canApproveKidsPayments =>
      isPrimaryGuardian || permissions.contains('APPROVE_KIDS_PAYMENTS');

  factory PlatformIdentity.fromJson(Map<String, dynamic> json) {
    final rawPermissions = json['permissions'];
    return PlatformIdentity(
      userId: (json['userId'] as num?)?.toInt() ?? 0,
      ciervoUserCode: json['ciervoUserCode']?.toString(),
      username: json['username']?.toString(),
      accountKind: json['accountKind']?.toString() ?? '',
      roleId: (json['roleId'] as num?)?.toInt(),
      countryCode: json['countryCode']?.toString(),
      isKid: json['isKid'] == true,
      isPrimaryGuardian: json['isPrimaryGuardian'] == true,
      permissions: rawPermissions is List
          ? rawPermissions.map((e) => e.toString()).toList(growable: false)
          : const [],
    );
  }
}

class PlatformOperationPreview {
  const PlatformOperationPreview({
    required this.type,
    required this.riskLevel,
    required this.riskScore,
    required this.blocked,
    required this.authorizationSteps,
    required this.requiresPin,
    required this.requiresOtp,
    required this.requiresBiometric,
    required this.requiresDeviceConfirmation,
  });

  final String type;
  final String riskLevel;
  final double riskScore;
  final bool blocked;
  final List<String> authorizationSteps;
  final bool requiresPin;
  final bool requiresOtp;
  final bool requiresBiometric;
  final bool requiresDeviceConfirmation;

  bool get parentApprovalRequired =>
      authorizationSteps.contains('PARENT_APPROVAL_REQUIRED');

  factory PlatformOperationPreview.fromJson(Map<String, dynamic> json) {
    final steps = json['authorizationSteps'];
    return PlatformOperationPreview(
      type: json['type']?.toString() ?? '',
      riskLevel: json['riskLevel']?.toString() ?? 'UNKNOWN',
      riskScore: (json['riskScore'] as num?)?.toDouble() ?? 0,
      blocked:
          json['blocked'] == true ||
          (steps is List && steps.contains('BLOCKED')),
      authorizationSteps: steps is List
          ? steps.map((e) => e.toString()).toList(growable: false)
          : const [],
      requiresPin: json['requiresPin'] == true,
      requiresOtp: json['requiresOtp'] == true,
      requiresBiometric: json['requiresBiometric'] == true,
      requiresDeviceConfirmation: json['requiresDeviceConfirmation'] == true,
    );
  }
}

class PlatformOperationStatus {
  const PlatformOperationStatus({
    required this.type,
    required this.id,
    required this.status,
    this.statusLabel,
    this.raw = const {},
  });

  final String type;
  final String id;
  final String status;
  final String? statusLabel;
  final Map<String, dynamic> raw;

  bool get isTerminal {
    final value = status.toUpperCase();
    return value.contains('PAID') ||
        value.contains('COMPLETED') ||
        value.contains('SUCCESS') ||
        value.contains('REJECTED') ||
        value.contains('EXPIRED') ||
        value.contains('CANCELLED') ||
        value.contains('CANCELED') ||
        value.contains('FAILED');
  }

  factory PlatformOperationStatus.fromJson(
    Map<String, dynamic> json, {
    required String type,
    required String id,
  }) {
    return PlatformOperationStatus(
      type: json['type']?.toString() ?? type,
      id: json['id']?.toString() ?? id,
      status:
          json['status']?.toString() ??
          json['statusLabel']?.toString() ??
          json['state']?.toString() ??
          '',
      statusLabel: json['statusLabel']?.toString(),
      raw: json,
    );
  }
}

class PlatformOperationPreviewRequest {
  const PlatformOperationPreviewRequest({
    required this.type,
    required this.amount,
    required this.currency,
    this.businessId,
    this.receiverUserId,
  });

  final String type;
  final double amount;
  final String currency;
  final int? businessId;
  final int? receiverUserId;

  Map<String, dynamic> toJson() => {
    'type': type,
    'amount': amount,
    'currency': currency,
    'businessId': businessId,
    'receiverUserId': receiverUserId,
  };
}
