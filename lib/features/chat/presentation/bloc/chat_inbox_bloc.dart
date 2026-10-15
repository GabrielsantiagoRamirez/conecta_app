import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/notifications/notifications_sync.dart';
import '../../data/chat_empty_dismiss_store.dart';
import '../../data/chat_inbox_repository.dart';
import '../../domain/entities/chat_inbox_item.dart';
import '../../domain/repositories/chat_repository.dart';

sealed class ChatInboxEvent {
  const ChatInboxEvent();
}

final class ChatInboxStarted extends ChatInboxEvent {
  const ChatInboxStarted({this.silent = false, this.folder = 'active'});

  final bool silent;
  final String folder;
}

final class ChatInboxDismissEmpty extends ChatInboxEvent {
  const ChatInboxDismissEmpty(this.ids);

  final List<String> ids;
}

final class ChatInboxLoadForwardTargets extends ChatInboxEvent {
  const ChatInboxLoadForwardTargets(this.sourceConversationId);

  final String sourceConversationId;
}

final class ChatInboxForward extends ChatInboxEvent {
  const ChatInboxForward({
    required this.sourceConversationId,
    required this.messageId,
    required this.targetConversationId,
    required this.comment,
  });

  final String sourceConversationId;
  final String messageId;
  final String targetConversationId;
  final String comment;
}

enum ChatInboxStatus { initial, loading, loaded, empty, failure }

enum ChatInboxForwardStatus { idle, loading, ready, sent, failure }

class ChatInboxState {
  const ChatInboxState({
    this.status = ChatInboxStatus.initial,
    this.items = const [],
    this.dismissedEmptyIds = const {},
    this.errorMessage,
    this.unread = 0,
    this.folder = 'active',
    this.forwardTargets = const [],
    this.forwardStatus = ChatInboxForwardStatus.idle,
    this.forwardMessage,
    this.forwardSeq = 0,
  });

  final ChatInboxStatus status;
  final List<ChatInboxItem> items;
  final Set<String> dismissedEmptyIds;
  final String? errorMessage;
  final int unread;
  final String folder;
  final List<ChatInboxItem> forwardTargets;
  final ChatInboxForwardStatus forwardStatus;
  final String? forwardMessage;
  final int forwardSeq;

  ChatInboxState copyWith({
    ChatInboxStatus? status,
    List<ChatInboxItem>? items,
    Set<String>? dismissedEmptyIds,
    String? errorMessage,
    int? unread,
    String? folder,
    List<ChatInboxItem>? forwardTargets,
    ChatInboxForwardStatus? forwardStatus,
    String? forwardMessage,
    int? forwardSeq,
    bool clearError = false,
  }) {
    return ChatInboxState(
      status: status ?? this.status,
      items: items ?? this.items,
      dismissedEmptyIds: dismissedEmptyIds ?? this.dismissedEmptyIds,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      unread: unread ?? this.unread,
      folder: folder ?? this.folder,
      forwardTargets: forwardTargets ?? this.forwardTargets,
      forwardStatus: forwardStatus ?? this.forwardStatus,
      forwardMessage: forwardMessage ?? this.forwardMessage,
      forwardSeq: forwardSeq ?? this.forwardSeq,
    );
  }
}

class ChatInboxBloc extends Bloc<ChatInboxEvent, ChatInboxState> {
  ChatInboxBloc(this._repository, this._dismissStore, this._chat)
    : super(const ChatInboxState()) {
    on<ChatInboxStarted>(_onLoad);
    on<ChatInboxDismissEmpty>(_onDismiss);
    on<ChatInboxLoadForwardTargets>(_onForwardTargets);
    on<ChatInboxForward>(_onForward, transformer: droppable());
  }

  final ChatInboxRepository _repository;
  final ChatEmptyDismissStore _dismissStore;
  final ChatRepository _chat;
  StreamSubscription<void>? _sync;

  @override
  Future<void> close() {
    _sync?.cancel();
    return super.close();
  }

  Future<void> _onLoad(
    ChatInboxStarted event,
    Emitter<ChatInboxState> emit,
  ) async {
    _sync ??= getIt<NotificationsSync>().onRefresh.listen((_) {
      if (!isClosed) {
        add(ChatInboxStarted(silent: true, folder: state.folder));
      }
    });
    if (!event.silent) {
      emit(
        state.copyWith(
          status: ChatInboxStatus.loading,
          folder: event.folder,
          clearError: true,
        ),
      );
    } else {
      emit(state.copyWith(folder: event.folder));
    }
    final dismissed = await _dismissStore.load();
    final result = await _repository.loadInbox(folder: event.folder);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) {
        final withMessages = items
            .where((item) => item.hasMessages && !dismissed.contains(item.id))
            .toList();
        emit(
          state.copyWith(
            status: items.isEmpty ? ChatInboxStatus.empty : ChatInboxStatus.loaded,
            items: items,
            dismissedEmptyIds: dismissed,
            unread: _repository.totalUnread(withMessages),
          ),
        );
      },
      failure: (error) {
        if (event.silent) return;
        emit(
          state.copyWith(
            status: ChatInboxStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _onDismiss(
    ChatInboxDismissEmpty event,
    Emitter<ChatInboxState> emit,
  ) async {
    await _dismissStore.dismissMany(event.ids);
    if (isClosed || emit.isDone) return;
    emit(
      state.copyWith(
        dismissedEmptyIds: {...state.dismissedEmptyIds, ...event.ids},
      ),
    );
  }

  Future<void> _onForwardTargets(
    ChatInboxLoadForwardTargets event,
    Emitter<ChatInboxState> emit,
  ) async {
    emit(state.copyWith(forwardStatus: ChatInboxForwardStatus.loading));
    final result = await _repository.loadInbox();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) {
        final targets = items
            .where((item) => item.id != event.sourceConversationId)
            .where((item) => item.source != ChatInboxSource.vakupli)
            .toList();
        emit(
          state.copyWith(
            forwardTargets: targets,
            forwardStatus: targets.isEmpty
                ? ChatInboxForwardStatus.failure
                : ChatInboxForwardStatus.ready,
            forwardMessage: targets.isEmpty
                ? 'No hay otros chats disponibles para reenviar.'
                : null,
            forwardSeq: state.forwardSeq + 1,
          ),
        );
      },
      failure: (_) => emit(
        state.copyWith(
          forwardTargets: const [],
          forwardStatus: ChatInboxForwardStatus.failure,
          forwardMessage: 'No hay otros chats disponibles para reenviar.',
          forwardSeq: state.forwardSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onForward(
    ChatInboxForward event,
    Emitter<ChatInboxState> emit,
  ) async {
    final result = await _chat.forwardMessage(
      sourceConversationId: event.sourceConversationId,
      messageId: event.messageId,
      targetConversationId: event.targetConversationId,
      comment: event.comment,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          forwardStatus: ChatInboxForwardStatus.sent,
          forwardMessage: 'Mensaje reenviado.',
          forwardSeq: state.forwardSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          forwardStatus: ChatInboxForwardStatus.failure,
          forwardMessage: UserErrorMessage.from(error),
          forwardSeq: state.forwardSeq + 1,
        ),
      ),
    );
  }
}
