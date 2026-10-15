import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../chat/domain/entities/chat_conversation.dart';
import '../../../chat/domain/repositories/chat_repository.dart';

sealed class PinChatShareEvent {
  const PinChatShareEvent();
}

final class PinChatShareStarted extends PinChatShareEvent {
  const PinChatShareStarted();
}

final class PinChatShareSend extends PinChatShareEvent {
  const PinChatShareSend({required this.conversationId, required this.pin});

  final String conversationId;
  final String pin;
}

class PinChatShareState {
  const PinChatShareState({
    this.loading = true,
    this.conversations = const [],
    this.errorMessage,
    this.sent = false,
  });

  final bool loading;
  final List<ChatConversation> conversations;
  final String? errorMessage;
  final bool sent;
}

class PinChatShareBloc extends Bloc<PinChatShareEvent, PinChatShareState> {
  PinChatShareBloc(this._chat) : super(const PinChatShareState()) {
    on<PinChatShareStarted>(_onStarted);
    on<PinChatShareSend>(_onSend, transformer: droppable());
  }

  final ChatRepository _chat;

  Future<void> _onStarted(
    PinChatShareStarted event,
    Emitter<PinChatShareState> emit,
  ) async {
    final result = await _chat.conversations();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        PinChatShareState(loading: false, conversations: items),
      ),
      failure: (error) => emit(
        PinChatShareState(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onSend(
    PinChatShareSend event,
    Emitter<PinChatShareState> emit,
  ) async {
    final result = await _chat.sendText(
      event.conversationId,
      'Te comparto mi PIN Ciervo para pagar: ${event.pin}',
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        PinChatShareState(
          loading: false,
          conversations: state.conversations,
          sent: true,
        ),
      ),
      failure: (error) => emit(
        PinChatShareState(
          loading: false,
          conversations: state.conversations,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }
}

Future<void> showPinChatShareSheet(BuildContext context, String pin) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => BlocProvider(
      create: (_) =>
          PinChatShareBloc(getIt<ChatRepository>())
            ..add(const PinChatShareStarted()),
      child: BlocConsumer<PinChatShareBloc, PinChatShareState>(
        listenWhen: (previous, current) =>
            current.sent || current.errorMessage != previous.errorMessage,
        listener: (context, state) {
          if (state.sent) {
            Navigator.pop(context);
            ScaffoldMessenger.of(sheetContext).showSnackBar(
              const SnackBar(content: Text('PIN enviado por el chat.')),
            );
          }
        },
        builder: (context, state) {
          return SafeArea(
            child: SizedBox(
              height: 360,
              child: state.loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      children: [
                        const ListTile(
                          title: Text('Compartir PIN en el chat'),
                        ),
                        if (state.errorMessage != null)
                          ListTile(title: Text(state.errorMessage!)),
                        if (state.conversations.isEmpty)
                          const ListTile(
                            title: Text('No tienes conversaciones abiertas.'),
                          ),
                        for (final conversation in state.conversations)
                          ListTile(
                            title: Text(
                              conversation.peerDisplayName ??
                                  conversation.title,
                            ),
                            subtitle: conversation.peerUsername == null
                                ? null
                                : Text('@${conversation.peerUsername}'),
                            onTap: () => context.read<PinChatShareBloc>().add(
                              PinChatShareSend(
                                conversationId: conversation.id,
                                pin: pin,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          );
        },
      ),
    ),
  );
}
