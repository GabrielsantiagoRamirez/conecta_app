import '../../../../core/errors/error_mapper.dart';
import '../../../../core/result/result.dart';
import '../../../../core/utils/image_upload_validator.dart';
import '../../domain/entities/chat_button.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../datasources/chat_remote_datasource.dart';
import '../chat_image_uploader.dart';
import '../dtos/chat_button_dto.dart';
import '../dtos/chat_dtos.dart';

class ChatRepositoryImpl implements ChatRepository {
  const ChatRepositoryImpl(this._remote);
  final ChatRemoteDataSource _remote;

  @override
  Future<Result<List<ChatConversation>>> conversations({String? folder}) =>
      _guard(
        () async => (await _remote.conversations(folder: folder))
            .whereType<Map<String, dynamic>>()
            .map(conversationFromJson)
            .toList(),
      );

  @override
  Future<Result<ChatConversation>> conversation(String id) =>
      _guard(() async => conversationFromJson(await _remote.conversation(id)));

  @override
  Future<Result<List<ChatMessage>>> messages(
    String id, {
    required int page,
    int pageSize = 50,
  }) => _guard(
    () async => (await _remote.messages(id, page, pageSize))
        .whereType<Map<String, dynamic>>()
        .map(messageFromJson)
        .toList()
        .reversed
        .toList(),
  );

  @override
  Future<Result<ChatConversation>> createBusinessConversation({
    required int businessId,
    required String title,
    int? reservationId,
    int? orderId,
  }) => _guard(
    () async => conversationFromJson(
      await _remote.createBusinessConversation(
        businessId: businessId,
        title: title,
        reservationId: reservationId,
        orderId: orderId,
      ),
    ),
  );

  @override
  Future<Result<ChatConversation>> createSupportConversation({
    required String title,
  }) => _guard(
    () async => conversationFromJson(
      await _remote.createSupportConversation(title: title),
    ),
  );

  @override
  Future<Result<ChatConversation>> createDirectConversation({
    required String targetUserId,
  }) => _guard(
    () async => conversationFromJson(
      await _remote.createDirectConversation(targetUserId: targetUserId),
    ),
  );

  @override
  Future<Result<ChatMessage>> forwardMessage({
    required String sourceConversationId,
    required String messageId,
    required String targetConversationId,
    String? comment,
  }) => _guard(
    () async => messageFromJson(
      await _remote.forwardMessage(
        conversationId: sourceConversationId,
        messageId: messageId,
        targetConversationId: targetConversationId,
        comment: comment,
      ),
    ),
  );

  @override
  Future<Result<ChatMessage>> sendText(
    String id,
    String body, {
    String? replyToMessageId,
  }) => _guard(
    () async => messageFromJson(
      await _remote.sendText(id, body, replyToMessageId: replyToMessageId),
    ),
  );

  @override
  Future<Result<ChatMessage>> sendTypedMessage(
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
  }) => _guard(
    () async => messageFromJson(
      await _remote.sendTypedMessage(
        id,
        messageType: messageType,
        body: body,
        metadataJson: metadataJson,
        attachmentUrl: attachmentUrl,
        mediaUrl: mediaUrl,
        thumbnailUrl: thumbnailUrl,
        storagePath: storagePath,
        mediaType: mediaType,
        replyToMessageId: replyToMessageId,
      ),
    ),
  );

  @override
  Future<Result<ChatMessage>> shareMovie({
    required String movieId,
    String? conversationId,
    String? chatId,
    String? ciervoId,
    String? message,
  }) => _guard(
    () async => messageFromJson(
      await _remote.shareMovie(
        movieId: movieId,
        conversationId: conversationId,
        chatId: chatId,
        ciervoId: ciervoId,
        message: message,
      ),
    ),
  );

  @override
  Future<Result<ChatMessage>> sendMedia(
    String id,
    String path,
    String fileName, {
    String? type,
    int? durationSeconds,
    String? replyToMessageId,
    String? body,
  }) => _guard(() async {
    final resolvedType =
        type ??
        (ImageUploadValidator.isAudio(path: path, fileName: fileName)
            ? 'Voice'
            : ImageUploadValidator.isVideo(path: path, fileName: fileName)
            ? 'Video'
            : 'Image');
    final useMultipart =
        resolvedType == 'Voice' ||
        resolvedType == 'Audio' ||
        resolvedType == 'Video' ||
        resolvedType == 'File' ||
        replyToMessageId != null;
    if (!useMultipart) {
      final uploaded = await const ChatImageUploader().uploadForConversation(
        conversationId: id,
        localPath: path,
        fileName: fileName,
      );
      if (uploaded != null) {
        return messageFromJson(
          await _remote.sendTypedMessage(
            id,
            messageType: resolvedType,
            body: body ?? '',
            mediaUrl: uploaded.mediaUrl,
            storagePath: uploaded.storagePath,
            mediaType: uploaded.mediaType,
            attachmentUrl: uploaded.mediaUrl,
            replyToMessageId: replyToMessageId,
          ),
        );
      }
    }
    return messageFromJson(
      await _remote.sendMedia(
        id,
        path,
        fileName,
        type: resolvedType,
        durationSeconds: durationSeconds,
        replyToMessageId: replyToMessageId,
        body: body,
      ),
    );
  });

  @override
  Future<Result<void>> toggleReaction({
    required String conversationId,
    required String messageId,
    required String emoji,
  }) => _guard(
    () => _remote.toggleReaction(
      conversationId: conversationId,
      messageId: messageId,
      emoji: emoji,
    ),
  );

  @override
  Future<Result<void>> markAsRead(String id) => _guard(() async {
    await _remote.markAsRead(id);
  });

  @override
  Future<Result<void>> reportConversation({
    required String conversationId,
    required String reason,
    String? description,
  }) => _guard(
    () => _remote.reportConversation(
      conversationId: conversationId,
      reason: reason,
      description: description,
    ),
  );

  @override
  Future<Result<void>> shareCommerce({
    required int targetUserId,
    required int businessId,
    String? message,
    String? conversationId,
  }) => _guard(() async {
    await _remote.shareTyped(
      path: 'commerce/share',
      targetUserId: targetUserId,
      conversationId: conversationId,
      message: message,
      extra: {'businessId': businessId},
    );
  });

  @override
  Future<Result<void>> shareQr({
    required int targetUserId,
    required String qrPayload,
    String? message,
    String? conversationId,
  }) => _guard(() async {
    await _remote.shareTyped(
      path: 'qr/share',
      targetUserId: targetUserId,
      conversationId: conversationId,
      message: message,
      extra: {'qrPayload': qrPayload},
    );
  });

  @override
  Future<Result<void>> sharePaymentRequest({
    required int targetUserId,
    required String paymentRequestId,
    String? message,
    String? conversationId,
  }) => _guard(() async {
    await _remote.shareTyped(
      path: 'payment-requests/share',
      targetUserId: targetUserId,
      conversationId: conversationId,
      message: message,
      extra: {'paymentRequestId': paymentRequestId},
    );
  });

  @override
  Future<Result<List<ChatButton>>> buttons() => _guard(() async {
    final raw = await _remote.buttons();
    return ChatButtonDto.listFrom(raw)
        .map((dto) => dto.toDomain())
        .where((button) => button.isVisibleOnMobile)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  });

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }
}
