// ignore_for_file: use_null_aware_elements

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/api_response_unwrapper.dart';
import '../../../../core/network/network_client.dart';
import '../dtos/nfc_dto.dart';
import '../dtos/payment_request_dto.dart';
import '../dtos/wallet_card_dto.dart';
import '../dtos/wallet_operation_dtos.dart';
import '../dtos/wallet_transaction_dto.dart';

abstract interface class WalletRemoteDataSource {
  Future<List<WalletCardDto>> cards();
  Future<WalletCardDto> cardDetail(String cardId);
  Future<List<WalletTransactionDto>> transactions(String cardId);
  Future<void> setPrimary(String cardId);
  Future<void> block(String cardId);
  Future<void> unblock(String cardId);
  Future<void> delete(String cardId);
  Future<Map<String, dynamic>> mercadoPagoConfig();
  Future<Map<String, dynamic>> myCiervoId();
  Future<RechargeIntentDto> createRechargeIntent(
    String cardId,
    double amount, {
    required String currency,
    required String idempotencyKey,
    required String description,
  });
  Future<RechargeIntentDto> rechargeIntent(String intentId);
  Future<RechargeIntentDto> syncRechargeIntent(String intentId);
  Future<ResolvedWalletUserDto> resolveUser(String ciervoUserCode);
  Future<List<TransferDirectoryEntryDto>> transferContacts({int take = 50});
  Future<List<TransferDirectoryEntryDto>> transferFavorites();
  Future<void> addTransferFavorite({
    String? targetUserId,
    String? targetCiervoUserCode,
    String? targetUsername,
  });
  Future<void> removeTransferFavorite(String favoriteUserId);
  Future<List<TransferDirectoryEntryDto>> transferRecent({int take = 20});
  Future<TransferResultDto> transfer({
    required String targetCiervoUserCode,
    required double amount,
    required String description,
    String? walletCardId,
    String currency = 'COP',
  });
  Future<PaymentRequestDto> requestMoney({
    String? payerUserId,
    String? payerCiervoUserCode,
    required double amount,
    required String description,
    String? chatConversationId,
    int? businessId,
    int? bookingId,
    String currency = 'COP',
    String? preferredPaymentMethod,
  });
  Future<RechargeIntentDto> rechargeByCiervoId({
    required String targetCiervoUserCode,
    required double amount,
    String? description,
    String currency = 'COP',
  });
  Future<List<PaymentRequestDto>> paymentRequestsInbox();
  Future<List<PaymentRequestDto>> paymentRequestsSent();
  Future<PaymentRequestDto> approvePaymentRequest(
    String id, {
    bool useBackupCard = false,
    String? familyPaymentCardId,
  });
  Future<PaymentRequestDto> rejectPaymentRequest(String id, String reason);
  Future<PaymentRequestDto> cancelPaymentRequest(String id);
  Future<NfcSessionDto> createNfcSession({
    required String walletCardId,
    required int businessId,
    required double amount,
    required String currency,
    required String idempotencyKey,
    String? description,
    int expirationSeconds = 60,
  });
  Future<NfcSessionDto> nfcSession(int sessionId);
  Future<void> cancelNfcSession(int sessionId);
  Future<List<PhysicalNfcCardDto>> physicalNfcCards();
  Future<PhysicalNfcCardDto> registerPhysicalNfcCard({
    required String cardId,
    required String cardUid,
    required String label,
    String? countryCode,
    String? purpose,
    int? childProfileId,
    String? holderFirstName,
    String? holderLastName,
    String? holderDocumentType,
    String? holderDocumentNumber,
    int? holderAge,
    String? holderGender,
  });
  Future<PhysicalNfcCardDto> updatePhysicalNfcCard({
    required int id,
    required String label,
    String? purpose,
    int? childProfileId,
  });
  Future<void> blockPhysicalNfcCard(int id);
  Future<void> unblockPhysicalNfcCard(int id);
  Future<void> revokePhysicalNfcCard(int id);
}

class DioWalletRemoteDataSource implements WalletRemoteDataSource {
  const DioWalletRemoteDataSource(this._client);

  final NetworkClient _client;

  @override
  Future<List<WalletCardDto>> cards() async {
    final response = await _client.dio.get<dynamic>('/api/wallet/cards');
    return WalletCardDto.listFrom(unwrapApiResponse(response.data));
  }

  @override
  Future<WalletCardDto> cardDetail(String cardId) async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/api/wallet/cards/$cardId',
    );
    return WalletCardDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<List<WalletTransactionDto>> transactions(String cardId) async {
    final response = await _client.dio.get<dynamic>(
      '/api/wallet/cards/$cardId/transactions',
    );
    return WalletTransactionDto.listFrom(unwrapApiResponse(response.data));
  }

  @override
  Future<void> setPrimary(String cardId) async {
    await _client.dio.post<void>('/api/wallet/cards/$cardId/set-primary');
  }

  @override
  Future<void> block(String cardId) async {
    await _client.dio.post<void>(
      '/api/wallet/cards/$cardId/block',
      data: const <String, dynamic>{},
    );
  }

  @override
  Future<void> unblock(String cardId) async {
    await _client.dio.post<void>('/api/wallet/cards/$cardId/unblock');
  }

  @override
  Future<void> delete(String cardId) async {
    await _client.dio.delete<void>('/api/wallet/cards/$cardId');
  }

  @override
  Future<Map<String, dynamic>> mercadoPagoConfig() async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/api/wallet/mercadopago/config',
    );
    return unwrapApiMap(response.data);
  }

  @override
  Future<Map<String, dynamic>> myCiervoId() async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/api/wallet/me/ciervo-id',
    );
    return unwrapApiMap(response.data);
  }

  @override
  Future<RechargeIntentDto> createRechargeIntent(
    String cardId,
    double amount, {
    required String currency,
    required String idempotencyKey,
    required String description,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/wallet/cards/$cardId/recharge-intents',
      data: {
        'amount': CountryRegistration.mercadoPagoCheckoutAmount(
          amount,
          currency,
        ),
        'currency': currency.toUpperCase(),
        'idempotencyKey': idempotencyKey,
        'description': description,
      },
    );
    return RechargeIntentDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<RechargeIntentDto> rechargeIntent(String intentId) async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/api/wallet/recharge-intents/$intentId',
    );
    return RechargeIntentDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<RechargeIntentDto> syncRechargeIntent(String intentId) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/wallet/recharge-intents/$intentId/sync',
      data: const <String, dynamic>{},
    );
    return RechargeIntentDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<ResolvedWalletUserDto> resolveUser(String ciervoUserCode) async {
    final lookup = ciervoUserCode.trim();
    if (lookup.isEmpty) {
      throw const AppException(
        message: 'Escribe el CIERVO ID o @usuario del destinatario.',
        code: 'LOOKUP_REQUIRED',
        statusCode: 400,
      );
    }
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/api/wallet/resolve-user/${Uri.encodeComponent(lookup)}',
    );
    return ResolvedWalletUserDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<List<TransferDirectoryEntryDto>> transferContacts({
    int take = 50,
  }) async {
    final response = await _client.dio.get<dynamic>(
      '/api/wallet/transfer/contacts',
      queryParameters: {'take': take},
    );
    return TransferDirectoryEntryDto.listFrom(unwrapApiList(response.data));
  }

  @override
  Future<List<TransferDirectoryEntryDto>> transferFavorites() async {
    final response = await _client.dio.get<dynamic>(
      '/api/wallet/transfer/favorites',
    );
    return TransferDirectoryEntryDto.listFrom(unwrapApiList(response.data));
  }

  @override
  Future<void> addTransferFavorite({
    String? targetUserId,
    String? targetCiervoUserCode,
    String? targetUsername,
  }) async {
    await _client.dio.post<void>(
      '/api/wallet/transfer/favorites',
      data: {
        if (targetUserId != null && targetUserId.isNotEmpty)
          'targetUserId': int.tryParse(targetUserId) ?? targetUserId,
        if (targetCiervoUserCode != null && targetCiervoUserCode.isNotEmpty)
          'targetCiervoUserCode': targetCiervoUserCode,
        if (targetUsername != null && targetUsername.isNotEmpty)
          'targetUsername': targetUsername.replaceFirst(RegExp(r'^@'), ''),
      },
    );
  }

  @override
  Future<void> removeTransferFavorite(String favoriteUserId) async {
    await _client.dio.delete<void>(
      '/api/wallet/transfer/favorites/$favoriteUserId',
    );
  }

  @override
  Future<List<TransferDirectoryEntryDto>> transferRecent({
    int take = 20,
  }) async {
    final response = await _client.dio.get<dynamic>(
      '/api/wallet/transfer/recent',
      queryParameters: {'take': take},
    );
    return TransferDirectoryEntryDto.listFrom(unwrapApiList(response.data));
  }

  @override
  Future<TransferResultDto> transfer({
    required String targetCiervoUserCode,
    required double amount,
    required String description,
    String? walletCardId,
    String currency = 'COP',
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/wallet/transfer',
      data: {
        'targetCiervoUserCode': targetCiervoUserCode,
        'amount': amount,
        'currency': currency,
        'idempotencyKey': _idempotencyKey('transfer', targetCiervoUserCode),
        'description': description,
        if (walletCardId != null)
          'walletCardId': int.tryParse(walletCardId) ?? walletCardId,
      },
    );
    return TransferResultDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<PaymentRequestDto> requestMoney({
    String? payerUserId,
    String? payerCiervoUserCode,
    required double amount,
    required String description,
    String? chatConversationId,
    int? businessId,
    int? bookingId,
    String currency = 'COP',
    String? preferredPaymentMethod,
  }) async {
    final seed = payerCiervoUserCode ?? payerUserId ?? 'unknown';
    final data = <String, dynamic>{
      'amount': amount,
      'currency': currency,
      'description': description,
      'purpose': bookingId != null ? 'ReservationPayment' : 'PayForMe',
      'idempotencyKey': bookingId != null
          ? _idempotencyKey('pay-for-me-reserva', '$bookingId')
          : _idempotencyKey('pay-for-me', seed),
    };
    if (payerCiervoUserCode != null && payerCiervoUserCode.isNotEmpty) {
      data['payerCiervoUserCode'] = payerCiervoUserCode;
    }
    if (payerUserId != null && payerUserId.isNotEmpty) {
      data['payerUserId'] = payerUserId;
    }
    if (businessId != null) {
      data['businessId'] = businessId;
    }
    if (bookingId != null) {
      data['bookingId'] = bookingId;
    }
    if (chatConversationId != null && chatConversationId.isNotEmpty) {
      data['chatConversationId'] =
          int.tryParse(chatConversationId) ?? chatConversationId;
    }
    final method = preferredPaymentMethod?.trim();
    if (method != null && method.isNotEmpty) {
      data['preferredPaymentMethod'] = method;
    }
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/payment-requests/pay-for-me',
      data: data,
    );
    return PaymentRequestDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<RechargeIntentDto> rechargeByCiervoId({
    required String targetCiervoUserCode,
    required double amount,
    String? description,
    String currency = 'COP',
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/wallet/recharge-by-ciervo-id',
      data: {
        'targetCiervoUserCode': targetCiervoUserCode,
        'amount': amount,
        'currency': currency,
        'description': description ?? 'Recarga CIERVO',
        'idempotencyKey': _idempotencyKey('recharge-cid', targetCiervoUserCode),
      },
    );
    return RechargeIntentDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<List<PaymentRequestDto>> paymentRequestsInbox() async {
    final response = await _client.dio.get<dynamic>(
      '/api/payment-requests/inbox',
    );
    return PaymentRequestDto.listFrom(unwrapApiResponse(response.data));
  }

  @override
  Future<List<PaymentRequestDto>> paymentRequestsSent() async {
    final response = await _client.dio.get<dynamic>(
      '/api/payment-requests/sent',
    );
    return PaymentRequestDto.listFrom(unwrapApiResponse(response.data));
  }

  @override
  Future<PaymentRequestDto> approvePaymentRequest(
    String id, {
    bool useBackupCard = false,
    String? familyPaymentCardId,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/payment-requests/$id/approve',
      data: {
        if (useBackupCard) 'useBackupCard': true,
        if (familyPaymentCardId != null && familyPaymentCardId.isNotEmpty)
          'familyPaymentCardId': familyPaymentCardId,
      },
    );
    return PaymentRequestDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<PaymentRequestDto> rejectPaymentRequest(
    String id,
    String reason,
  ) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/payment-requests/$id/reject',
      data: {'reason': reason},
    );
    return PaymentRequestDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<PaymentRequestDto> cancelPaymentRequest(String id) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/payment-requests/$id/cancel',
    );
    return PaymentRequestDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<NfcSessionDto> createNfcSession({
    required String walletCardId,
    required int businessId,
    required double amount,
    required String currency,
    required String idempotencyKey,
    String? description,
    int expirationSeconds = 60,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/wallet/nfc/sessions',
      data: {
        'idempotencyKey': idempotencyKey,
        'walletCardId': int.tryParse(walletCardId) ?? walletCardId,
        'businessId': businessId,
        'amount': amount,
        'currency': currency,
        'expirationSeconds': expirationSeconds,
        ?description: description,
      },
    );
    return NfcSessionDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<NfcSessionDto> nfcSession(int sessionId) async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/api/wallet/nfc/sessions/$sessionId',
    );
    return NfcSessionDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<void> cancelNfcSession(int sessionId) async {
    await _client.dio.post<void>('/api/wallet/nfc/sessions/$sessionId/cancel');
  }

  @override
  Future<List<PhysicalNfcCardDto>> physicalNfcCards() async {
    final response = await _client.dio.get<dynamic>(
      '/api/wallet/nfc/physical-cards',
    );
    return PhysicalNfcCardDto.listFrom(unwrapApiList(response.data));
  }

  @override
  Future<PhysicalNfcCardDto> registerPhysicalNfcCard({
    required String cardId,
    required String cardUid,
    required String label,
    String? countryCode,
    String? purpose,
    int? childProfileId,
    String? holderFirstName,
    String? holderLastName,
    String? holderDocumentType,
    String? holderDocumentNumber,
    int? holderAge,
    String? holderGender,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/wallet/cards/$cardId/physical-nfc',
      data: {
        'uid': cardUid,
        'cardUid': cardUid,
        'label': label,
        if (countryCode != null && countryCode.isNotEmpty)
          'countryCode': countryCode.toUpperCase(),
        if (purpose != null && purpose.isNotEmpty) 'purpose': purpose,
        if (childProfileId != null) 'childProfileId': childProfileId,
        if (holderFirstName != null && holderFirstName.isNotEmpty)
          'holderFirstName': holderFirstName,
        if (holderLastName != null && holderLastName.isNotEmpty)
          'holderLastName': holderLastName,
        if (holderDocumentType != null && holderDocumentType.isNotEmpty)
          'holderDocumentType': holderDocumentType,
        if (holderDocumentNumber != null && holderDocumentNumber.isNotEmpty)
          'holderDocumentNumber': holderDocumentNumber,
        if (holderAge != null) 'holderAge': holderAge,
        if (holderGender != null && holderGender.isNotEmpty)
          'holderGender': holderGender,
      },
    );
    return PhysicalNfcCardDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<void> blockPhysicalNfcCard(int id) async {
    await _client.dio.post<void>('/api/wallet/physical-nfc/$id/block');
  }

  @override
  Future<PhysicalNfcCardDto> updatePhysicalNfcCard({
    required int id,
    required String label,
    String? purpose,
    int? childProfileId,
  }) async {
    final response = await _client.dio.put<Map<String, dynamic>>(
      '/api/wallet/physical-nfc/$id',
      data: {
        'label': label,
        if (purpose != null && purpose.isNotEmpty) 'purpose': purpose,
        if (childProfileId != null) 'childProfileId': childProfileId,
      },
    );
    return PhysicalNfcCardDto.fromJson(unwrapApiMap(response.data));
  }

  @override
  Future<void> unblockPhysicalNfcCard(int id) async {
    await _client.dio.post<void>('/api/wallet/physical-nfc/$id/unblock');
  }

  @override
  Future<void> revokePhysicalNfcCard(int id) async {
    await _client.dio.post<void>('/api/wallet/physical-nfc/$id/revoke');
  }

  String _idempotencyKey(String prefix, String seed) {
    return '$prefix-$seed-${DateTime.now().microsecondsSinceEpoch}';
  }
}
