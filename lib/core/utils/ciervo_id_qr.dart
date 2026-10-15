import 'dart:convert';

/// Utilidades para QR y payloads de CIERVO ID.
abstract final class CiervoIdQr {
  static final _codePattern = RegExp(
    r'CIERVO-[A-Z0-9-]+',
    caseSensitive: false,
  );

  static String payloadForCode(String code) {
    final normalized = code.trim().toUpperCase();
    return 'ciervo://user/$normalized';
  }

  /// Extrae un CIERVO ID desde texto plano, URI o JSON simple.
  static String? parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final direct = _codePattern.firstMatch(trimmed);
    if (direct != null) return direct.group(0)!.toUpperCase();

    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      if (uri.scheme == 'ciervo' && uri.pathSegments.isNotEmpty) {
        final last = uri.pathSegments.last;
        final fromUri = _codePattern.firstMatch(last);
        if (fromUri != null) return fromUri.group(0)!.toUpperCase();
      }
      final queryCode =
          uri.queryParameters['ciervoUserCode'] ?? uri.queryParameters['code'];
      if (queryCode != null) {
        final fromQuery = _codePattern.firstMatch(queryCode);
        if (fromQuery != null) return fromQuery.group(0)!.toUpperCase();
      }
    }

    if (trimmed.contains('ciervoUserCode')) {
      final fromJson = _codePattern.firstMatch(trimmed);
      if (fromJson != null) return fromJson.group(0)!.toUpperCase();
    }

    return null;
  }

  /// Extrae `paymentPinId` de un QR de PIN semanal o de pago.
  static String? parsePaymentPinId(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.scheme.toLowerCase() == 'ciervo') {
      final queryId =
          uri.queryParameters['paymentPinId'] ??
          uri.queryParameters['pinId'] ??
          uri.queryParameters['id'];
      if (queryId != null && RegExp(r'^\d+$').hasMatch(queryId)) {
        return queryId;
      }
      final host = uri.host.toLowerCase();
      if (host == 'pin' || host == 'payment-pin' || host == 'pindunk') {
        final last = uri.pathSegments.isEmpty
            ? ''
            : uri.pathSegments.last;
        if (RegExp(r'^\d+$').hasMatch(last)) return last;
      }
      if (uri.pathSegments.contains('pin')) {
        final idx = uri.pathSegments.indexOf('pin');
        if (idx + 1 < uri.pathSegments.length) {
          final id = uri.pathSegments[idx + 1];
          if (RegExp(r'^\d+$').hasMatch(id)) return id;
        }
      }
    }

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        final id =
            decoded['paymentPinId'] ?? decoded['pinId'] ?? decoded['id'];
        final text = '$id'.trim();
        if (RegExp(r'^\d+$').hasMatch(text)) return text;
      }
    } catch (_) {}

    return null;
  }
}
