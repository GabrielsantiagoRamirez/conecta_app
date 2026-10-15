import '../../../../core/errors/error_mapper.dart';
import '../../../../core/network/api_response_unwrapper.dart';
import '../../../../core/network/network_client.dart';
import '../../../../core/result/result.dart';
import '../domain/payment_engine_models.dart';

class PaymentEngineRepository {
  PaymentEngineRepository(this._client);

  final NetworkClient _client;
  static const _base = '/api/v1/payments/requests';

  Future<Result<PaymentEngineRequest>> create(
    CreatePaymentEngineCommand command,
  ) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      _base,
      data: command.toJson(),
    );
    return PaymentEngineRequest.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<List<PaymentEngineRequest>>> inbox() => _list('$_base/inbox');

  Future<Result<List<PaymentEngineRequest>>> sent() => _list('$_base/sent');

  Future<Result<List<PaymentEngineRequest>>> pendingAuthorizations() =>
      _list('$_base/authorizations/pending');

  Future<Result<PaymentEngineRequest>> detail(int id) => _guard(() async {
    final response = await _client.dio.get<dynamic>('$_base/$id');
    return PaymentEngineRequest.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<PaymentEngineRequest>> authorize(int id) => _guard(() async {
    final response = await _client.dio.post<dynamic>('$_base/$id/authorize');
    return PaymentEngineRequest.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<PaymentEngineRequest>> reject(int id, {String? reason}) =>
      _guard(() async {
        final response = await _client.dio.post<dynamic>(
          '$_base/$id/reject',
          data: {if (reason != null && reason.isNotEmpty) 'reason': reason},
        );
        return PaymentEngineRequest.fromJson(unwrapApiMap(response.data));
      });

  Future<Result<PaymentEngineRequest>> pay(int id) => _guard(() async {
    final response = await _client.dio.post<dynamic>('$_base/$id/pay');
    return PaymentEngineRequest.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<PaymentEngineRequest>> cancel(int id) => _guard(() async {
    final response = await _client.dio.post<dynamic>('$_base/$id/cancel');
    return PaymentEngineRequest.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<PaymentEngineRequest>> updateAmount(
    int id, {
    required double amount,
    bool isFinal = true,
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '$_base/$id/amount',
      data: {'amount': amount, 'isFinal': isFinal},
    );
    return PaymentEngineRequest.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<PaymentEngineRequest>> resolvePublic({
    String? token,
    String? payload,
    String? pin,
  }) => _guard(() async {
    if (token != null &&
        token.isNotEmpty &&
        (payload == null || payload.isEmpty) &&
        (pin == null || pin.isEmpty)) {
      try {
        final response = await _client.dio.get<dynamic>(
          '/api/v1/payments/pay/$token',
        );
        return PaymentEngineRequest.fromJson(unwrapApiMap(response.data));
      } catch (_) {}
    }
    final response = await _client.dio.post<dynamic>(
      '/api/v1/payments/qr/resolve',
      data: {
        if (payload != null && payload.isNotEmpty) 'payload': payload,
        if (token != null && token.isNotEmpty) 'token': token,
        if (pin != null && pin.isNotEmpty) 'pin': pin,
      },
    );
    return PaymentEngineRequest.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<List<PaymentEngineRequest>>> _list(String path) =>
      _guard(() async {
        final response = await _client.dio.get<dynamic>(path);
        return unwrapApiList(response.data)
            .whereType<Map>()
            .map(
              (item) => PaymentEngineRequest.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList(growable: false);
      });

  Future<Result<T>> _guard<T>(Future<T> Function() run) async {
    try {
      return Success(await run());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}
