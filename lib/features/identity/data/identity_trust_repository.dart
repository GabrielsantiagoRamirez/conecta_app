import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_response_unwrapper.dart';
import '../../../core/network/network_client.dart';
import '../../../core/result/result.dart';
import 'identity_trust_models.dart';

class IdentityTrustRepository {
  const IdentityTrustRepository(this._client);
  final NetworkClient _client;

  Future<Result<GlobalIdentity>> me() => _guard(() async {
    final response = await _client.dio.get<dynamic>('/api/identity/me');
    return GlobalIdentity.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<PrivacyCheck>> privacyCheck({
    required int peerUserId,
    String intent = 'message',
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/identity/privacy-check',
      data: {
        'peerUserId': peerUserId,
        'intent': intent,
        'app': 'ciervo',
      },
    );
    return PrivacyCheck.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<PeerSecurityNotice>> peerSecurity(int peerUserId) =>
      _guard(() async {
        final response = await _client.dio.get<dynamic>(
          '/api/identity/peers/$peerUserId/security',
        );
        return PeerSecurityNotice.fromJson(unwrapApiMap(response.data));
      });

  Future<Result<KidsServiceAuthorization>> kidsService({
    String service = 'ciervo_club',
  }) => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/identity/kids/services',
      queryParameters: {'service': service},
    );
    return KidsServiceAuthorization.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<void>> appeal(String message) => _guard(() async {
    await _client.dio.post<dynamic>(
      '/api/security/appeals',
      data: {'message': message.trim()},
    );
  });

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}
