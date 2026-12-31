import '../../core/network/api_response_unwrapper.dart';
import '../../core/network/network_client.dart';

class TransConectaPayRepository {
  const TransConectaPayRepository(this._client);

  final NetworkClient _client;
  static const _base = '/api/trans-conecta/pay';

  Future<Map<String, dynamic>> loadQr() async =>
      unwrapApiMap((await _client.dio.get<dynamic>('$_base/qr')).data);

  Future<Map<String, dynamic>> configureQr(Map<String, dynamic> config) async =>
      unwrapApiMap(
        (await _client.dio.put<dynamic>('$_base/qr', data: config)).data,
      );

  Future<Map<String, dynamic>> resolve(String qr) async => unwrapApiMap(
    (await _client.dio.post<dynamic>('$_base/resolve', data: {'qr': qr})).data,
  );

  Future<Map<String, dynamic>> quote(Map<String, dynamic> draft) async =>
      unwrapApiMap(
        (await _client.dio.post<dynamic>('$_base/sessions', data: draft)).data,
      );

  Future<Map<String, dynamic>> session(
    String id, {
    String? authorizationKey,
  }) async {
    final path = '$_base/sessions/${Uri.encodeComponent(id)}';
    final response = authorizationKey == null
        ? await _client.dio.get<dynamic>(path)
        : await _client.dio.post<dynamic>(
            '$path/authorize',
            data: {'idempotencyKey': authorizationKey},
          );
    return unwrapApiMap(response.data);
  }
}
