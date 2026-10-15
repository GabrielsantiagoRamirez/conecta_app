sealed class ChatEvent {
  const ChatEvent();
}

final class ChatLoadConversations extends ChatEvent {
  const ChatLoadConversations();
}

final class ChatOpen extends ChatEvent {
  const ChatOpen(this.id);

  final String id;
}

final class ChatLoadMore extends ChatEvent {
  const ChatLoadMore();
}

final class ChatSend extends ChatEvent {
  const ChatSend(this.body, {this.replyToMessageId});

  final String body;
  final String? replyToMessageId;
}

final class ChatSendMedia extends ChatEvent {
  const ChatSendMedia(
    this.path,
    this.fileName, {
    this.type,
    this.durationSeconds,
    this.replyToMessageId,
    this.body,
  });

  final String path;
  final String fileName;
  final String? type;
  final int? durationSeconds;
  final String? replyToMessageId;
  final String? body;
}

final class ChatSendLocation extends ChatEvent {
  const ChatSendLocation({
    required this.latitude,
    required this.longitude,
    this.label,
  });

  final double latitude;
  final double longitude;
  final String? label;
}

final class ChatToggleReaction extends ChatEvent {
  const ChatToggleReaction(this.messageId, this.emoji);

  final String messageId;
  final String emoji;
}

final class ChatClearSafetyWarning extends ChatEvent {
  const ChatClearSafetyWarning();
}

final class ChatLoadPeerNotice extends ChatEvent {
  const ChatLoadPeerNotice(this.peerUserId);

  final int? peerUserId;
}

final class ChatReport extends ChatEvent {
  const ChatReport({required this.conversationId, required this.reason});

  final String conversationId;
  final String reason;
}

final class ChatShareCurrentLocation extends ChatEvent {
  const ChatShareCurrentLocation();
}
