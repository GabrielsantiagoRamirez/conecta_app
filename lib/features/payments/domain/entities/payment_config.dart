class PaymentConfig {
  const PaymentConfig({
    required this.provider,
    required this.enabled,
    required this.isSandbox,
    required this.publicKey,
    required this.currency,
    this.countryCode = '',
    this.countryFromProfile = false,
    this.assumedDefaultCountry = false,
    this.successUrl,
    this.failureUrl,
    this.pendingUrl,
  });

  static const assumedCountryUserMessage =
      'Completa el país en tu perfil y vuelve a iniciar sesión. '
      'Sin país, Mercado Pago asume Colombia y el pago en Chile no funciona.';

  final String provider;
  final bool enabled;
  final bool isSandbox;
  final String publicKey;
  final String currency;
  final String countryCode;
  final bool countryFromProfile;
  final bool assumedDefaultCountry;
  final String? successUrl;
  final String? failureUrl;
  final String? pendingUrl;

  String get normalizedCountryCode => countryCode.trim().toUpperCase();

  /// País para tokenizer: el del API, nunca un default local a CO.
  String? get tokenizerCountryCode {
    if (normalizedCountryCode.isNotEmpty) return normalizedCountryCode;
    return null;
  }

  String? get mercadoPagoBlockReason {
    if (assumedDefaultCountry) return assumedCountryUserMessage;
    if (!enabled) {
      return 'Mercado Pago no está habilitado en este momento.';
    }
    if (publicKey.trim().isEmpty) {
      return 'Falta la clave pública de Mercado Pago. Cierra sesión y vuelve a entrar.';
    }
    return null;
  }
}
