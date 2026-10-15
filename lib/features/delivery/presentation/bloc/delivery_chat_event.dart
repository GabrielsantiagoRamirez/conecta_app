import 'dart:async';

sealed class DeliveryChatEvent {
  const DeliveryChatEvent();
}

final class DeliveryChatListStarted extends DeliveryChatEvent {
  DeliveryChatListStarted({this.showLoading = true, this.completer});

  final bool showLoading;
  final Completer<void>? completer;
}

final class DeliveryChatMessagesStarted extends DeliveryChatEvent {
  const DeliveryChatMessagesStarted(this.conversationId);

  final String conversationId;
}

final class DeliveryChatLoadMore extends DeliveryChatEvent {
  const DeliveryChatLoadMore(this.conversationId);

  final String conversationId;
}

final class DeliveryChatSend extends DeliveryChatEvent {
  const DeliveryChatSend({required this.conversationId, required this.body});

  final String conversationId;
  final String body;
}
