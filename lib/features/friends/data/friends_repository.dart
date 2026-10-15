import 'package:dio/dio.dart';

import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_response_unwrapper.dart';
import '../../../core/network/network_client.dart';
import '../../../core/result/result.dart';
import 'friends_models.dart';

class FriendsRepository {
  const FriendsRepository(this._client);
  final NetworkClient _client;

  static const _app = 'ciervo';

  Future<Result<SocialPrivacySettings>> settings() => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/friends/settings',
      queryParameters: {'app': _app},
    );
    return SocialPrivacySettings.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<SocialPrivacySettings>> updateSettings({
    required bool allowStrangerSearch,
    required bool allowInternationalSearch,
    bool allowMessagesBeforeAccept = false,
    String whoCanContact = 'RequireApproval',
  }) => _guard(() async {
    final response = await _client.dio.put<dynamic>(
      '/api/friends/settings',
      data: {
        'app': _app,
        'whoCanContact': whoCanContact,
        'allowMessagesBeforeAccept': allowMessagesBeforeAccept,
        'allowStrangerSearch': allowStrangerSearch,
        'allowInternationalSearch': allowInternationalSearch,
      },
    );
    return SocialPrivacySettings.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<FriendListPage>> list({
    String query = '',
    bool chatPicker = false,
    int page = 1,
  }) => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/friends',
      queryParameters: {
        'app': _app,
        'chatPicker': chatPicker,
        'page': page,
        'pageSize': 40,
        if (query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    return FriendListPage.fromJson(_asMap(response.data));
  });

  Future<Result<FriendListPage>> search({
    required String query,
    bool allowStrangers = false,
    bool international = false,
  }) => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/friends/search',
      queryParameters: {
        'app': _app,
        'q': query.trim(),
        'allowStrangers': allowStrangers,
        'international': international,
        'pageSize': 40,
      },
    );
    return FriendListPage.fromJson(_asMap(response.data));
  });

  Future<Result<FriendListPage>> requests() => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/friends/requests',
      queryParameters: {'app': _app},
    );
    return FriendListPage.fromJson(_asMap(response.data));
  });

  Future<Result<FriendProfile>> profile(String userId) => _guard(() async {
    final response = await _client.dio.get<dynamic>(
      '/api/friends/users/$userId',
      queryParameters: {'app': _app},
    );
    return FriendProfile.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<FriendProfile>> addFriend({
    String? userId,
    String? username,
    String? ciervoUserCode,
    String? message,
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/friends',
      data: {
        'app': _app,
        if (userId != null && userId.isNotEmpty)
          'userId': int.tryParse(userId) ?? userId,
        if (username != null && username.isNotEmpty) 'username': username,
        if (ciervoUserCode != null && ciervoUserCode.isNotEmpty)
          'ciervoUserCode': ciervoUserCode,
        if (message != null && message.isNotEmpty) 'message': message,
      },
    );
    return FriendProfile.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<FriendProfile>> accept(int friendshipId) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/friends/$friendshipId/accept',
    );
    return FriendProfile.fromJson(unwrapApiMap(response.data));
  });

  Future<Result<void>> reject(int friendshipId) => _guard(() async {
    await _client.dio.post<dynamic>('/api/friends/$friendshipId/reject');
  });

  Future<Result<FriendProfile>> tutorApprove(int friendshipId) =>
      _guard(() async {
        final response = await _client.dio.post<dynamic>(
          '/api/friends/$friendshipId/tutor-approve',
        );
        return FriendProfile.fromJson(unwrapApiMap(response.data));
      });

  Future<Result<void>> remove(int friendshipId) => _guard(() async {
    await _client.dio.delete<dynamic>('/api/friends/$friendshipId');
  });

  Future<Result<PhoneContactSyncResult>> syncContacts({
    required String country,
    required List<Map<String, String>> phones,
  }) => _guard(() async {
    final response = await _client.dio.post<dynamic>(
      '/api/friends/contacts/sync',
      data: {
        'country': country,
        'replaceAll': true,
        'phones': phones,
      },
    );
    return PhoneContactSyncResult.fromJson(unwrapApiMap(response.data));
  });

  Map<String, dynamic> _asMap(dynamic data) {
    try {
      return unwrapApiMap(data);
    } catch (_) {
      final list = unwrapApiList(data);
      return {'items': list, 'total': list.length};
    }
  }

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } on DioException catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}
