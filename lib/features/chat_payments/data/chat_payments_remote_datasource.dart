// ignore_for_file: use_null_aware_elements

import '../../../../core/network/api_response_unwrapper.dart';
import '../../../../core/network/network_client.dart';
import '../../payments/data/dtos/payment_dtos.dart';

class ChatPaymentsRemoteDataSource {
  const ChatPaymentsRemoteDataSource(this._client);
  final NetworkClient _client;

  Future<Map<String, String>> _paymentContext(String currency) async {
    final response = await _client.dio.get<Map<String, dynamic>>('/api/payments/config');
    final config = PaymentConfigDto.fromJson(unwrapApiMap(response.data));
    final country = config.countryCode.trim().toUpperCase();
    final serverCurrency = config.currency.trim().toUpperCase();
    final requestedCurrency = currency.trim().toUpperCase();
    if ((country == 'CO' && serverCurrency == 'COP') ||
        (country == 'CL' && serverCurrency == 'CLP')) {
      if (requestedCurrency != serverCurrency) {
        throw StateError('La moneda del pago no coincide con el país configurado en el backend.');
      }
      return {'countryCode': country, 'currency': serverCurrency};
    }
    throw StateError('El backend no devolvió un país y moneda compatibles para el pago.');
  }

  Future<Map<String, dynamic>> pay({
    String? chatConversationId,
    String? targetCiervoUserCode,
    String? targetUserId,
    int? businessId,
    required double amount,
    required String description,
    required String currency,
  }) async {
    final paymentContext = await _paymentContext(currency);
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/chat-payments/pay',
      data: {
        if (targetCiervoUserCode != null && targetCiervoUserCode.isNotEmpty)
          'targetCiervoUserCode': _normalizeCiervoCode(targetCiervoUserCode),
        if (targetUserId != null && targetUserId.isNotEmpty)
          'targetUserId': int.tryParse(targetUserId) ?? targetUserId,
        if (businessId != null) 'businessId': businessId,
        'amount': amount,
        ...paymentContext,
        'description': description,
        if (chatConversationId != null && chatConversationId.isNotEmpty)
          'chatConversationId':
              int.tryParse(chatConversationId) ?? chatConversationId,
        'idempotencyKey':
            'chat-pay-${chatConversationId ?? 'p2p'}-${DateTime.now().millisecondsSinceEpoch}',
      },
    );
    return unwrapApiMap(response.data);
  }

  String _normalizeCiervoCode(String raw) {
    var value = raw.trim();
    if (value.startsWith('@')) {
      value = value.substring(1).trim();
    }
    return value.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  }

  Future<Map<String, dynamic>> sendGift({
    String? chatConversationId,
    required String targetCiervoUserCode,
    required double amount,
    required String giftType,
    String? message,
    String? walletCardId,
    String? targetUserId,
    int? businessId,
    required String currency,
  }) async {
    final paymentContext = await _paymentContext(currency);
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/chat-payments/gift',
      data: {
        'giftType': giftType,
        if (targetCiervoUserCode.isNotEmpty)
          'targetCiervoUserCode': targetCiervoUserCode,
        if (targetUserId != null && targetUserId.isNotEmpty)
          'targetUserId': int.tryParse(targetUserId) ?? targetUserId,
        if (businessId != null) 'businessId': businessId,
        'amount': amount,
        ...paymentContext,
        if (message != null && message.isNotEmpty) 'message': message,
        if (walletCardId != null && walletCardId.isNotEmpty)
          'walletCardId': int.tryParse(walletCardId) ?? walletCardId,
        if (chatConversationId != null && chatConversationId.isNotEmpty)
          'chatConversationId':
              int.tryParse(chatConversationId) ?? chatConversationId,
        'idempotencyKey':
            'chat-gift-${chatConversationId ?? 'p2p'}-${DateTime.now().millisecondsSinceEpoch}',
      },
    );
    return unwrapApiMap(response.data);
  }
}
