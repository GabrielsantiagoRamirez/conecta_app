abstract final class TransConectaScope {
  static const _retired = {
    'ai',
    'kids',
    'kid',
    'kid-login',
    'kid-register',
    'kids-v2',
    'kids-payment',
    'master',
    'movie',
    'movies',
    'movie-requests',
    'move',
    'nfc',
    'point',
    'vaku',
    'vakupli',
    'vakuply',
    'vacu',
    'loyalty',
    'cashback',
    'bonus',
    'bonuses',
    'coupon',
    'coupons',
    'reward',
    'rewards',
    'family',
    'family-payments',
    'family-chat',
    'secure-shipment',
    'secure-shipments',
    'commercial-trial',
    'membership',
    'memberships',
    'benefit',
    'benefits',
  };

  static bool hidesPath(String path) {
    final uri = Uri.tryParse(path);
    return uri != null &&
        uri.pathSegments.any(
          (segment) => _retired.contains(segment.toLowerCase()),
        );
  }

  static bool hidesNotification(String value) {
    final text = value
        .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .toLowerCase();
    if (hidesPath(text)) return true;
    return text.split(RegExp(r'[^a-z0-9-]+')).any(_retired.contains) ||
        text.contains('secure_shipment');
  }
}
