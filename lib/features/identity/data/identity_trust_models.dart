class GlobalIdentity {
  const GlobalIdentity({
    required this.globalUserId,
    required this.username,
    required this.displayName,
    this.ciervoUserCode,
    this.securityStatus = 'NORMAL',
    this.restricted = false,
    this.activeRestrictions = const [],
  });

  factory GlobalIdentity.fromJson(Map<String, dynamic> json) => GlobalIdentity(
    globalUserId: _int(json['globalUserId'] ?? json['userId']),
    username: '${json['username'] ?? ''}',
    displayName: '${json['displayName'] ?? ''}',
    ciervoUserCode: _opt(json['ciervoUserCode']),
    securityStatus: '${json['securityStatus'] ?? 'NORMAL'}'.toUpperCase(),
    restricted: json['restricted'] == true,
    activeRestrictions: _strings(json['activeRestrictions']),
  );

  final int globalUserId;
  final String username;
  final String displayName;
  final String? ciervoUserCode;
  final String securityStatus;
  final bool restricted;
  final List<String> activeRestrictions;

  static int _int(dynamic value) =>
      value is int ? value : int.tryParse('$value') ?? 0;

  static String? _opt(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty || text.toLowerCase() == 'null') {
      return null;
    }
    return text;
  }

  static List<String> _strings(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map((item) => '$item').where((item) => item.isNotEmpty).toList();
  }
}

class PrivacyCheck {
  const PrivacyCheck({
    required this.globalUserId,
    required this.decision,
    this.username = '',
    this.displayName = '',
    this.reason,
    this.canMessage = false,
    this.canCall = false,
    this.canVideo = false,
    this.peerSecurityNotice,
  });

  factory PrivacyCheck.fromJson(Map<String, dynamic> json) => PrivacyCheck(
    globalUserId: GlobalIdentity._int(json['globalUserId'] ?? json['peerUserId']),
    username: '${json['username'] ?? ''}',
    displayName: '${json['displayName'] ?? ''}',
    decision: '${json['decision'] ?? 'request'}'.toLowerCase(),
    reason: GlobalIdentity._opt(json['reason']),
    canMessage: json['canMessage'] == true,
    canCall: json['canCall'] == true,
    canVideo: json['canVideo'] == true,
    peerSecurityNotice: GlobalIdentity._opt(json['peerSecurityNotice']),
  );

  final int globalUserId;
  final String username;
  final String displayName;
  final String decision;
  final String? reason;
  final bool canMessage;
  final bool canCall;
  final bool canVideo;
  final String? peerSecurityNotice;

  bool get isAllowed => decision == 'allowed';
  bool get needsRequest => decision == 'request';
  bool get isBlocked => decision == 'blocked';

  String get userMessage {
    switch ((reason ?? '').toUpperCase()) {
      case 'BLOCKED':
        return 'No puedes contactar a esta persona.';
      case 'ACCOUNT_RESTRICTED':
        return 'Tu cuenta no puede agregar nuevos contactos ahora.';
      case 'CALLS_RESTRICTED':
        return 'Las llamadas están restringidas en tu cuenta.';
      case 'CONTACT_DISABLED':
        return 'Esta persona no recibe contactos nuevos.';
      case 'CONTACTS_ONLY':
      case 'FRIENDSHIP_REQUIRED':
        return 'Envía una solicitud de amistad. El chat se abre cuando acepte.';
      default:
        if (isBlocked) return 'No puedes contactar a esta persona.';
        if (needsRequest) {
          return 'Envía una solicitud de amistad. El chat se abre cuando acepte.';
        }
        return '';
    }
  }
}

class PeerSecurityNotice {
  const PeerSecurityNotice({
    required this.globalUserId,
    required this.level,
    this.message,
  });

  factory PeerSecurityNotice.fromJson(Map<String, dynamic> json) =>
      PeerSecurityNotice(
        globalUserId: GlobalIdentity._int(json['globalUserId']),
        level: '${json['level'] ?? 'NORMAL'}'.toUpperCase(),
        message: GlobalIdentity._opt(json['message']),
      );

  final int globalUserId;
  final String level;
  final String? message;

  bool get shouldShow {
    if (level == 'NORMAL' || level.isEmpty) return false;
    return message != null && message!.trim().isNotEmpty;
  }

  String get publicLevel {
    switch (level) {
      case 'CAUTION':
        return 'Precaución';
      case 'HIGH':
        return 'Alto';
      case 'RESTRICTED':
        return 'Restringido';
      default:
        return 'Normal';
    }
  }
}

class KidsServiceAuthorization {
  const KidsServiceAuthorization({
    required this.globalUserId,
    required this.authorized,
    required this.permission,
    this.username = '',
    this.isKids = false,
    this.service = 'ciervo_club',
    this.masterUserId,
    this.message,
  });

  factory KidsServiceAuthorization.fromJson(Map<String, dynamic> json) =>
      KidsServiceAuthorization(
        globalUserId: GlobalIdentity._int(json['globalUserId']),
        username: '${json['username'] ?? ''}',
        isKids: json['isKids'] == true,
        authorized: json['authorized'] == true,
        service: '${json['service'] ?? 'ciervo_club'}',
        permission: '${json['permission'] ?? 'denied'}'.toLowerCase(),
        masterUserId: GlobalIdentity._int(json['masterUserId']) == 0
            ? null
            : GlobalIdentity._int(json['masterUserId']),
        message: GlobalIdentity._opt(json['message']),
      );

  final int globalUserId;
  final String username;
  final bool isKids;
  final bool authorized;
  final String service;
  final String permission;
  final int? masterUserId;
  final String? message;

  bool get isDenied => permission == 'denied' || !authorized;
  bool get needsMaster => permission == 'requires_approval';

  String get userMessage {
    if (message != null && message!.trim().isNotEmpty) return message!;
    if (needsMaster) return 'Pide autorización a tu Master para continuar.';
    if (isDenied) return 'Se notificará al Master.';
    return '';
  }
}
