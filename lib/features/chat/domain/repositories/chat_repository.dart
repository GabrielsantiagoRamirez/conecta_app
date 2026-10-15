import '../../../../core/result/result.dart';
import '../entities/chat_button.dart';
import '../entities/chat_conversation.dart';
import '../entities/chat_message.dart';

abstract interface class ChatRepository {
  Future<Result<List<ChatConversation>>> conversations({String? folder});
  Future<Result<ChatConversation>> conversation(String id);
  Future<Result<List<ChatMessage>>> messages(
    String id, {
    required int page,
    int pageSize = 50,
  });
  Future<Result<ChatConversation>> createBusinessConversation({
    required int businessId,
    required String title,
    int? reservationId,
    int? orderId,
  });
  Future<Result<ChatConversation>> createSupportConversation({
    required String title,
  });
  Future<Result<ChatConversation>> createDirectConversation({
    required String targetUserId,
  });
  Future<Result<ChatMessage>> forwardMessage({
    required String sourceConversationId,
    required String messageId,
    required String targetConversationId,
    String? comment,
  });
  Future<Result<ChatMessage>> sendText(
    String id,
    String body, {
    String? replyToMessageId,
  });
  Future<Result<ChatMessage>> sendMedia(
    String id,
    String path,
    String fileName, {
    String? type,
    int? durationSeconds,
    String? replyToMessageId,
    String? body,
  });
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
  });
  Future<Result<ChatMessage>> shareMovie({
    required String movieId,
    String? conversationId,
    String? chatId,
    String? ciervoId,
    String? message,
  });
  Future<Result<List<ChatButton>>> buttons();
  Future<Result<void>> markAsRead(String id);
  Future<Result<void>> reportConversation({
    required String conversationId,
    required String reason,
    String? description,
  });
  Future<Result<void>> shareCommerce({
    required int targetUserId,
    required int businessId,
    String? message,
    String? conversationId,
  });
  Future<Result<void>> shareQr({
    required int targetUserId,
    required String qrPayload,
    String? message,
    String? conversationId,
  });
  Future<Result<void>> sharePaymentRequest({
    required int targetUserId,
    required String paymentRequestId,
    String? message,
    String? conversationId,
  });
  Future<Result<void>> toggleReaction({
    required String conversationId,
    required String messageId,
    required String emoji,
  });
}
