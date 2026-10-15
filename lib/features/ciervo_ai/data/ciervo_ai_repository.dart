import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_response_unwrapper.dart';
import '../../../core/network/network_client.dart';
import '../../../core/result/result.dart';
import '../../../core/utils/idempotency_key.dart';
import '../domain/ciervo_ai_models.dart';

class CiervoAiRepository {
  CiervoAiRepository(this._client);

  final NetworkClient _client;
  static const _base = '/api/v1/ai';
  static const product = 'Ciervo';

  /// Reusa la misma clave si Mercado Pago no abrió o el primer POST falló a medias.
  String? _checkoutIdempotencyKey;

  Future<Result<CiervoAiStatus>> status() => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '$_base/status',
      queryParameters: {'product': product},
    );
    return CiervoAiStatus.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<CiervoAiCheckout>> checkout() => _guard(() async {
    _checkoutIdempotencyKey ??= IdempotencyKey.generate();
    final response = await _client.dio.post<dynamic>(
      '$_base/checkout',
      data: {
        'product': product,
        'idempotencyKey': _checkoutIdempotencyKey,
      },
    );
    return CiervoAiCheckout.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<CiervoAiChatReply>> chat({
    required String message,
    String agent = 'core',
    String? contextJson,
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '$_base/chat',
      data: {
        'product': product,
        'agent': agent,
        'message': message,
        if (contextJson != null && contextJson.isNotEmpty)
          'contextJson': contextJson,
      },
    );
    return CiervoAiChatReply.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<T>> _guard<T>(Future<T> Function() run) async {
    try {
      return Success(await run());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}
