class PaymentEngineRequest {
  const PaymentEngineRequest({
    required this.id,
    required this.mode,
    required this.origin,
    required this.paymentMethod,
    required this.authorizationType,
    required this.amount,
    required this.currency,
    required this.status,
    this.publicCode,
    this.securityToken,
    this.pinCode,
    this.payUrl,
    this.qrPayload,
    this.modeName,
    this.statusName,
    this.concept,
    this.creatorUserId,
    this.payerUserId,
    this.beneficiaryUserId,
    this.authorizerUserId,
    this.businessId,
    this.creatorName,
    this.payerName,
    this.beneficiaryName,
    this.authorizerName,
    this.businessName,
    this.estimatedAmount,
    this.finalAmount,
    this.requiresLogin = false,
    this.expiresAt,
    this.createdAt,
    this.paidAt,
    this.paymentReceiptId,
  });

  final int id;
  final int mode;
  final String origin;
  final String paymentMethod;
  final String authorizationType;
  final double amount;
  final String currency;
  final int status;
  final String? publicCode;
  final String? securityToken;
  final String? pinCode;
  final String? payUrl;
  final String? qrPayload;
  final String? modeName;
  final String? statusName;
  final String? concept;
  final int? creatorUserId;
  final int? payerUserId;
  final int? beneficiaryUserId;
  final int? authorizerUserId;
  final int? businessId;
  final String? creatorName;
  final String? payerName;
  final String? beneficiaryName;
  final String? authorizerName;
  final String? businessName;
  final double? estimatedAmount;
  final double? finalAmount;
  final bool requiresLogin;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final String? paymentReceiptId;

  double get displayAmount => finalAmount ?? estimatedAmount ?? amount;

  String get counterpartyName {
    final names = [
      beneficiaryName,
      payerName,
      creatorName,
      businessName,
      authorizerName,
    ];
    for (final name in names) {
      if (name != null && name.trim().isNotEmpty) return name.trim();
    }
    return 'Ciervo';
  }

  bool get isPayable =>
      status == 1 ||
      status == 2 ||
      status == 3 ||
      status == 5 ||
      _statusKey.contains('SENT') ||
      _statusKey.contains('VIEWED') ||
      _statusKey.contains('PENDING') ||
      _statusKey.contains('AUTHORIZED');

  bool get needsAuthorization =>
      status == 4 || _statusKey.contains('REQUIRES_AUTHORIZATION');

  bool get isCancellable =>
      status <= 3 ||
      _statusKey.contains('CREATED') ||
      _statusKey.contains('SENT') ||
      _statusKey.contains('VIEWED') ||
      _statusKey.contains('PENDING');

  bool get canEditAmount => isCancellable && !needsAuthorization;

  bool get isPaid => status == 7 || _statusKey.contains('PAID');

  String get _statusKey => (statusName ?? '').toUpperCase();

  String get sharePayload {
    final qr = qrPayload?.trim();
    if (qr != null && qr.isNotEmpty) return qr;
    final url = payUrl?.trim();
    if (url != null && url.isNotEmpty) return url;
    final token = securityToken?.trim();
    if (token != null && token.isNotEmpty) return 'CIERVO:PAY:$token';
    return publicCode ?? '';
  }

  String get statusLabel {
    final named = statusName?.trim();
    if (named != null && named.isNotEmpty) return named;
    return switch (status) {
      0 => 'Creada',
      1 => 'Enviada',
      2 => 'Vista',
      3 => 'Pendiente',
      4 => 'Requiere autorización',
      5 => 'Autorizada',
      6 => 'Procesando',
      7 => 'Pagada',
      8 => 'Rechazada',
      9 => 'Cancelada',
      10 => 'Expirada',
      11 => 'Fallida',
      12 => 'Saldo insuficiente',
      13 => 'Bloqueada',
      _ => 'Pendiente',
    };
  }

  factory PaymentEngineRequest.fromJson(Map<String, dynamic> json) {
    return PaymentEngineRequest(
      id: _int(json['id']),
      publicCode: _str(json['publicCode'] ?? json['publicCode']),
      securityToken: _str(json['securityToken'] ?? json['securityToken']),
      pinCode: _str(json['pinCode'] ?? json['pinCode']),
      payUrl: _str(json['payUrl'] ?? json['payUrl']),
      qrPayload: _str(json['qrPayload'] ?? json['qrPayload']),
      mode: _int(json['mode']),
      modeName: _str(json['modeName'] ?? json['modeName']),
      origin: _str(json['origin']) ?? 'USER',
      paymentMethod: _str(json['paymentMethod'] ?? json['paymentMethod']) ?? 'WALLET',
      authorizationType:
          _str(json['authorizationType'] ?? json['authorizationType']) ?? 'NONE',
      creatorUserId: _intOrNull(json['creatorUserId'] ?? json['creatorUserId']),
      payerUserId: _intOrNull(json['payerUserId']),
      beneficiaryUserId: _intOrNull(json['beneficiaryUserId']),
      authorizerUserId: _intOrNull(
        json['authorizerUserId'] ?? json['authorizerUserId'],
      ),
      businessId: _intOrNull(json['businessId']),
      creatorName: _str(json['creatorName']),
      payerName: _str(json['payerName']),
      beneficiaryName: _str(json['beneficiaryName']),
      authorizerName: _str(json['authorizerName'] ?? json['authorizerName']),
      businessName: _str(json['businessName']),
      amount: _num(json['amount']),
      estimatedAmount: _numOrNull(
        json['estimatedAmount'] ?? json['estimatedAmount'],
      ),
      finalAmount: _numOrNull(json['finalAmount']),
      currency: _str(json['currency']) ?? 'COP',
      concept: _str(json['concept']),
      status: _int(json['status']),
      statusName: _str(json['statusName'] ?? json['statusName']),
      requiresLogin:
          json['requiresLogin'] == true || json['requiresLogin'] == true,
      expiresAt: _date(json['expiresAt']),
      createdAt: _date(json['createdAt']),
      paidAt: _date(json['paidAt']),
      paymentReceiptId: _str(
        json['paymentReceiptId'] ?? json['paymentReceiptId'],
      ),
    );
  }

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  static int? _intOrNull(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value');
  }

  static double _num(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }

  static double? _numOrNull(Object? value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse('$value');
  }

  static String? _str(Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty || text.toLowerCase() == 'null') {
      return null;
    }
    return text;
  }

  static DateTime? _date(Object? value) {
    final text = _str(value);
    if (text == null) return null;
    return DateTime.tryParse(text);
  }
}

class CreatePaymentEngineCommand {
  const CreatePaymentEngineCommand({
    required this.mode,
    required this.origin,
    required this.amount,
    required this.currency,
    this.paymentMethod = 'WALLET',
    this.authorizationType = 'NONE',
    this.payerUsername,
    this.payerCiervoUserCode,
    this.authorizerUserId,
    this.concept,
    this.generatePin = true,
    this.expiresInMinutes = 1440,
  });

  final int mode;
  final String origin;
  final String paymentMethod;
  final String authorizationType;
  final String? payerUsername;
  final String? payerCiervoUserCode;
  final int? authorizerUserId;
  final double amount;
  final String currency;
  final String? concept;
  final bool generatePin;
  final int expiresInMinutes;

  Map<String, dynamic> toJson() => {
    'mode': mode,
    'origin': origin,
    'paymentMethod': paymentMethod,
    'authorizationType': authorizationType,
    if (payerUsername != null && payerUsername!.isNotEmpty)
      'payerUsername': payerUsername,
    if (payerCiervoUserCode != null && payerCiervoUserCode!.isNotEmpty)
      'payerCiervoUserCode': payerCiervoUserCode,
    if (authorizerUserId != null) 'authorizerUserId': authorizerUserId,
    'amount': amount,
    'currency': currency,
    if (concept != null && concept!.isNotEmpty) 'concept': concept,
    'generatePin': generatePin,
    'expiresInMinutes': expiresInMinutes,
  };
}

abstract final class PaymentEngineToken {
  static String? fromRaw(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      final segments = uri.pathSegments
          .where((segment) => segment.isNotEmpty)
          .toList();
      final payIndex = segments.indexWhere(
        (segment) => segment.toLowerCase() == 'pay',
      );
      if (payIndex >= 0 && payIndex + 1 < segments.length) {
        return segments[payIndex + 1];
      }
    }
    final upper = value.toUpperCase();
    const prefixes = ['CIERVO:PAY:', 'CIERVO:PAY:'];
    for (final prefix in prefixes) {
      if (upper.startsWith(prefix)) {
        return value.substring(prefix.length).trim();
      }
    }
    return null;
  }

  static bool looksLikeEnginePayload(String raw) {
    final value = raw.trim().toUpperCase();
    return value.contains('CIERVO:PAY:') ||
        value.contains('CIERVO:PAY:') ||
        value.contains('/PAY/');
  }

  static bool looksLikePin(String raw) =>
      RegExp(r'^\d{6}$').hasMatch(raw.trim());
}
