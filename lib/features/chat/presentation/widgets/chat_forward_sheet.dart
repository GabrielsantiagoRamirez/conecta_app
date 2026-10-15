import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../data/chat_empty_dismiss_store.dart';
import '../../data/chat_inbox_repository.dart';
import '../../domain/entities/chat_inbox_item.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../bloc/chat_inbox_bloc.dart';

Future<bool> showChatForwardSheet(
  BuildContext context, {
  required ChatMessage message,
  required String sourceConversationId,
}) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => BlocProvider(
      create: (_) => ChatInboxBloc(
        getIt<ChatInboxRepository>(),
        getIt<ChatEmptyDismissStore>(),
        getIt<ChatRepository>(),
      )..add(ChatInboxLoadForwardTargets(sourceConversationId)),
      child: _ChatForwardSheet(
        message: message,
        sourceConversationId: sourceConversationId,
      ),
    ),
  );
  return sent ?? false;
}

class _ChatForwardSheet extends StatelessWidget {
  const _ChatForwardSheet({
    required this.message,
    required this.sourceConversationId,
  });

  final ChatMessage message;
  final String sourceConversationId;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChatInboxBloc, ChatInboxState>(
      listenWhen: (previous, current) =>
          previous.forwardSeq != current.forwardSeq,
      listener: (context, state) async {
        final text = state.forwardMessage;
        if (state.forwardStatus == ChatInboxForwardStatus.failure) {
          if (text != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(text)));
          }
          Navigator.pop(context, false);
          return;
        }
        if (state.forwardStatus == ChatInboxForwardStatus.ready) return;
        if (state.forwardStatus != ChatInboxForwardStatus.sent) return;
        if (text != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(text)));
        }
        Navigator.pop(context, true);
      },
      builder: (context, state) {
        if (state.forwardStatus == ChatInboxForwardStatus.loading ||
            state.forwardStatus == ChatInboxForwardStatus.idle) {
          return const SafeArea(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                title: Text('Reenviar a...'),
                subtitle: Text('Elige la conversacion destino'),
              ),
              for (final item in state.forwardTargets)
                ListTile(
                  leading: Icon(_iconForSource(item)),
                  title: Text(item.conversation.title),
                  subtitle: Text(
                    item.conversation.lastMessage?.trim().isNotEmpty == true
                        ? item.conversation.lastMessage!.trim()
                        : item.kindLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _confirm(context, item),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirm(BuildContext context, ChatInboxItem selected) async {
    final commentController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reenviar mensaje'),
        content: TextField(
          controller: commentController,
          decoration: const InputDecoration(hintText: 'Comentario opcional'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reenviar'),
          ),
        ],
      ),
    );
    final comment = commentController.text.trim();
    commentController.dispose();
    if (confirmed != true || !context.mounted) return;
    context.read<ChatInboxBloc>().add(
      ChatInboxForward(
        sourceConversationId: sourceConversationId,
        messageId: message.id,
        targetConversationId: selected.id,
        comment: comment,
      ),
    );
  }
}

IconData _iconForSource(ChatInboxItem item) => switch (item.source) {
  ChatInboxSource.family => Icons.family_restroom_outlined,
  ChatInboxSource.vakupli => Icons.groups_outlined,
  _ => Icons.chat_bubble_outline,
};
