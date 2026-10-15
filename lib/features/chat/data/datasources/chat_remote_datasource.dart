import '../../../../core/network/api_response_unwrapper.dart';
import '../../../../core/network/network_client.dart';
import 'package:dio/dio.dart';

class ChatRemoteDataSource {
  const ChatRemoteDataSource(this._client);
  final NetworkClient _client;
  static const _base = '/api/v1/chat';

  Future<List<dynamic>> conversations({String? folder}) async => unwrapApiList(
    (await _client.dio.get<dynamic>(
      '$_base/conversations',
      queryParameters: {
        if (folder != null && folder.isNotEmpty) 'folder': folder,
      },
    )).data,
  );

  Future<Map<String, dynamic>> conversation(String id) async => unwrapApiMap(
    (await _client.dio.get<dynamic>('$_base/conversations/$id')).data,
  );

  Future<List<dynamic>> messages(String id, int page, int pageSize) async =>
      unwrapApiList(
        (await _client.dio.get<dynamic>(
          '$_base/conversations/$id/messages',
          queryParameters: {'page': page, 'pageSize': pageSize},
        )).data,
      );

  Future<Map<String, dynamic>> createDirectConversation({
    required String targetUserId,
  }) async => unwrapApiMap(
    (await _client.dio.post<dynamic>(
      '$_base/conversations',
      data: {
        'type': 'Direct',
        'targetUserId': int.tryParse(targetUserId) ?? targetUserId,
      },
    )).data,
  );

  Future<Map<String, dynamic>> forwardMessage({
    required String conversationId,
    required String messageId,
    required String targetConversationId,
    String? comment,
  }) async => unwrapApiMap(
    (await _client.dio.post<dynamic>(
      '$_base/conversations/$conversationId/messages/$messageId/forward',
      data: {
        'targetConversationId':
            int.tryParse(targetConversationId) ?? targetConversationId,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      },
    )).data,
  );

  Future<Map<String, dynamic>> createSupportConversation({
    required String title,
  }) async => unwrapApiMap(
    (await _client.dio.post<dynamic>(
      '$_base/conversations',
      data: {'type': 'Support', 'title': title},
    )).data,
  );

  Future<Map<String, dynamic>> createBusinessConversation({
    required int businessId,
    required String title,
    int? reservationId,
    int? orderId,
  }) async => unwrapApiMap(
    (await _client.dio.post<dynamic>(
      '$_base/conversations',
      data: {
        'type': 'Business',
        'businessId': businessId,
        'reservationId': reservationId,
        'orderId': orderId,
        'title': title,
      },
    )).data,
  );

  Future<Map<String, dynamic>> sendText(
    String id,
    String body, {
    String? replyToMessageId,
  }) async => unwrapApiMap(
    (await _client.dio.post<dynamic>(
      '$_base/conversations/$id/messages',
      data: {
        'messageType': 'Text',
        'body': body,
        'attachmentUrl': null,
        'metadataJson': null,
        if (replyToMessageId != null && replyToMessageId.isNotEmpty)
          'replyToMessageId': int.tryParse(replyToMessageId) ?? replyToMessageId,
      },
    )).data,
  );

  Future<Map<String, dynamic>> sendMedia(
    String id,
    String path,
    String fileName, {
    String? type,
    int? durationSeconds,
    String? replyToMessageId,
    String? body,
  }) async => unwrapApiMap(
    (await _client.dio.post<dynamic>(
      '$_base/conversations/$id/messages/media',
      data: FormData.fromMap({
        'file': await MultipartFile.fromFile(path, filename: fileName),
        if (type != null && type.isNotEmpty) 'type': type,
        if (durationSeconds != null) 'durationSeconds': durationSeconds,
        if (replyToMessageId != null && replyToMessageId.isNotEmpty)
          'replyToMessageId': replyToMessageId,
        if (body != null && body.isNotEmpty) 'body': body,
      }),
    )).data,
  );

  Future<void> toggleReaction({
    required String conversationId,
    required String messageId,
    required String emoji,
  }) async {
    await _client.dio.post<dynamic>(
      '$_base/conversations/$conversationId/messages/$messageId/reactions',
      data: {'emoji': emoji},
    );
  }

  Future<void> markAsRead(String id) async {
    await _client.dio.post<void>('$_base/conversations/$id/read');
  }

  Future<List<dynamic>> buttons() async =>
      unwrapApiList((await _client.dio.get<dynamic>('$_base/buttons')).data);

  Future<Map<String, dynamic>> shareMovie({
    required String movieId,
    String? conversationId,
    String? chatId,
    String? ciervoId,
    String? message,
  }) async => unwrapApiMap(
    (await _client.dio.post<dynamic>(
      '$_base/typed/movie/share',
      data: {
        if (conversationId != null && conversationId.trim().isNotEmpty)
          'conversationId':
              int.tryParse(conversationId.trim()) ?? conversationId.trim(),
        if (chatId != null && chatId.trim().isNotEmpty)
          'chatId': int.tryParse(chatId.trim()) ?? chatId.trim(),
        if (ciervoId != null && ciervoId.trim().isNotEmpty)
          'ciervoId': ciervoId.trim(),
        'movieId': movieId,
        if (message != null && message.trim().isNotEmpty)
          'message': message.trim(),
      },
    )).data,
  );

  Future<Map<String, dynamic>> shareTyped({
    required String path,
    required int targetUserId,
    String? conversationId,
    String? message,
    Map<String, dynamic>? extra,
  }) async => unwrapApiMap(
    (await _client.dio.post<dynamic>(
      '$_base/$path',
      data: {
        'targetUserId': targetUserId,
        if (conversationId != null && conversationId.trim().isNotEmpty)
          'conversationId':
              int.tryParse(conversationId.trim()) ?? conversationId.trim(),
        if (message != null && message.trim().isNotEmpty)
          'message': message.trim(),
        ...?extra,
      },
    )).data,
  );

  Future<Map<String, dynamic>> sendTypedMessage(
    String id, {
    required String messageType,
    String? body,
    String? metadataJson,
    String? attachmentUrl,
    String? mediaUrl,
    String? thumbnailUrl,
    String? storagePath,
    String? mediaType,
    String? replyToMessageId,
  }) async => unwrapApiMap(
    (await _client.dio.post<dynamic>(
      '$_base/conversations/$id/messages',
      data: {
        'messageType': messageType,
        'body': ?body,
        'metadataJson': ?metadataJson,
        'attachmentUrl': ?attachmentUrl,
        'mediaUrl': ?mediaUrl,
        'thumbnailUrl': ?thumbnailUrl,
        'storagePath': ?storagePath,
        'mediaType': ?mediaType,
        if (replyToMessageId != null && replyToMessageId.isNotEmpty)
          'replyToMessageId': int.tryParse(replyToMessageId) ?? replyToMessageId,
      },
    )).data,
  );

  Future<void> reportConversation({
    required String conversationId,
    required String reason,
    String? description,
  }) async {
    await _client.dio.post<void>(
      '$_base/conversations/$conversationId/report',
      data: {
        'reason': reason,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
  }
}
