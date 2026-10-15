import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../bloc/delivery_chat_bloc.dart';

class DeliveryChatPage extends StatelessWidget {
  const DeliveryChatPage({required this.conversationId, this.title, super.key});

  final String conversationId;
  final String? title;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        DeliveryChatBloc(getIt<DeliveryRepository>())
          ..add(DeliveryChatMessagesStarted(conversationId)),
    child: _DeliveryChatView(conversationId: conversationId, title: title),
  );
}

class _DeliveryChatView extends StatefulWidget {
  const _DeliveryChatView({required this.conversationId, this.title});

  final String conversationId;
  final String? title;

  @override
  State<_DeliveryChatView> createState() => _DeliveryChatViewState();
}

class _DeliveryChatViewState extends State<_DeliveryChatView> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  int _seenNotice = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 150) {
      context.read<DeliveryChatBloc>().add(
        DeliveryChatLoadMore(widget.conversationId),
      );
    }
  }

  void _send() {
    final state = context.read<DeliveryChatBloc>().state;
    if (state.sending || _text.text.trim().isEmpty) return;
    context.read<DeliveryChatBloc>().add(
      DeliveryChatSend(
        conversationId: widget.conversationId,
        body: _text.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DeliveryChatBloc, DeliveryChatState>(
      listenWhen: (previous, current) =>
          previous.noticeNonce != current.noticeNonce ||
          (previous.sending && !current.sending),
      listener: (context, state) {
        if (state.noticeNonce != _seenNotice) {
          _seenNotice = state.noticeNonce;
          if (state.notice != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.notice!)));
          }
          return;
        }
        _text.clear();
      },
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: Text(widget.title ?? 'Chat de entregas')),
        body: Column(
          children: [
            Expanded(
              child: state.showThreadSpinner
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: state.messages.length,
                      itemBuilder: (context, index) {
                        final message = state.messages[index];
                        final own = message['isOwnMessage'] == true;
                        return Align(
                          alignment: own
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            padding: const EdgeInsets.all(AppSpacing.md),
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .78,
                            ),
                            decoration: BoxDecoration(
                              color: own
                                  ? Theme.of(
                                      context,
                                    ).colorScheme.primaryContainer
                                  : Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (message['senderRole'] != null)
                                  Text(
                                    '${message['senderRole']}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelSmall,
                                  ),
                                Text('${message['body'] ?? ''}'),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        enabled: !state.sending,
                        decoration: const InputDecoration(
                          hintText: 'Escribe un mensaje',
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    IconButton(
                      onPressed: state.sending ? null : _send,
                      icon: state.sending
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
