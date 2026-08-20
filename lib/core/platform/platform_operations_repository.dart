import '../errors/error_mapper.dart';
import '../network/api_response_unwrapper.dart';
import '../network/network_client.dart';
import '../result/result.dart';
import 'platform_models.dart';

class PlatformOperationsRepository {
  const PlatformOperationsRepository(this._client);

  final NetworkClient _client;

  Future<Result<PlatformIdentity>> identityMe() => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/platform/identity/me',
    );
    return PlatformIdentity.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<PlatformOperationPreview>> preview(
    PlatformOperationPreviewRequest request,
  ) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/platform/operations/preview',
      data: request.toJson(),
    );
    return PlatformOperationPreview.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<PlatformOperationStatus>> status({
    required String type,
    required String id,
  }) => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/platform/operations/status',
      queryParameters: {'type': type, 'id': id},
    );
    return PlatformOperationStatus.fromJson(
      unwrapApiMap(response.data),
      type: type,
      id: id,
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
