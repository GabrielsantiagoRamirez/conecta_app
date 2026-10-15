import 'package:flutter/material.dart';

import '../../chat/presentation/bloc/direct_chat_start_bloc.dart';
import '../../chat/presentation/pages/chat_conversation_page.dart';

Future<void> startCiervoDirectChat(
  BuildContext context, {
  required String peerUserId,
  String? title,
  bool requestIfNeeded = true,
}) async {
  final id = int.tryParse(peerUserId);
  if (id == null || id <= 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No encontramos a esta persona.')),
    );
    return;
  }

  final bloc = DirectChatStartBloc.create()
    ..add(
      DirectChatStartRequested(
        peerUserId: peerUserId,
        requestIfNeeded: requestIfNeeded,
      ),
    );
  final ready = await bloc.stream.firstWhere((state) => state.done);
  final conversationId = ready.conversationId;
  final notice = ready.notice;
  await bloc.close();
  if (!context.mounted) return;

  if (conversationId != null) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatConversationPage(
          conversationId: conversationId,
          title: title,
        ),
      ),
    );
    return;
  }
  if (notice != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
  }
}
