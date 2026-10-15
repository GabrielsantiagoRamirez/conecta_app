import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/notifications/notifications_sync.dart';
import '../../../identity/data/identity_trust_repository.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../cubit/chat_state.dart';
import 'chat_event.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  ChatBloc(this._repository) : super(const ChatState()) {
    on<ChatLoadConversations>(_onLoadConversations);
    on<ChatOpen>(_onOpen);
    on<ChatLoadMore>(_onLoadMore, transformer: sequential());
    on<ChatSend>(_onSend, transformer: droppable());
    on<ChatSendMedia>(_onSendMedia, transformer: droppable());
    on<ChatSendLocation>(_onSendLocation, transformer: droppable());
    on<ChatToggleReaction>(_onToggleReaction);
    on<ChatClearSafetyWarning>(_onClearSafetyWarning);
    on<ChatLoadPeerNotice>(_onLoadPeerNotice);
    on<ChatReport>(_onReport, transformer: droppable());
    on<ChatShareCurrentLocation>(
      _onShareCurrentLocation,
      transformer: droppable(),
    );
  }

  final ChatRepository _repository;
  static const _pageSize = 50;

  bool _open(Emitter<ChatState> emit) => !isClosed && !emit.isDone;

  Future<void> _onLoadConversations(
    ChatLoadConversations event,
    Emitter<ChatState> emit,
  ) async {
    emit(state.copyWith(status: ChatStatus.loading, clearError: true));
    final result = await _repository.conversations();
    if (!_open(emit)) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: items.isEmpty ? ChatStatus.empty : ChatStatus.loaded,
          conversations: items,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: ChatStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onOpen(ChatOpen event, Emitter<ChatState> emit) async {
    emit(state.copyWith(status: ChatStatus.loading, clearError: true));
    final detail = await _repository.conversation(event.id);
    if (!_open(emit)) return;
    final buttons = await _repository.buttons();
    if (!_open(emit)) return;
    final messages = await _repository.messages(
      event.id,
      page: 1,
      pageSize: _pageSize,
    );
    if (!_open(emit)) return;
    final chatButtons = buttons.when(
      success: (items) => items,
      failure: (_) => state.chatButtons,
    );
    detail.when(
      success: (conversation) => messages.when(
        success: (items) {
          emit(
            state.copyWith(
              status: ChatStatus.loaded,
              conversation: conversation,
              messages: items,
              page: 1,
              hasMore: items.length == _pageSize,
              chatButtons: chatButtons,
            ),
          );
          _repository.markAsRead(event.id);
          add(ChatLoadPeerNotice(conversation.peerUserId));
        },
        failure: (error) => emit(
          state.copyWith(
            status: ChatStatus.failure,
            conversation: conversation,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: ChatStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onLoadMore(ChatLoadMore event, Emitter<ChatState> emit) async {
    final conversation = state.conversation;
    if (conversation == null || !state.hasMore || state.isLoadingMore) return;
    emit(state.copyWith(isLoadingMore: true));
    final nextPage = state.page + 1;
    final result = await _repository.messages(
      conversation.id,
      page: nextPage,
      pageSize: _pageSize,
    );
    if (!_open(emit)) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          messages: [...state.messages, ...items],
          page: nextPage,
          hasMore: items.length == _pageSize,
          isLoadingMore: false,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onSend(ChatSend event, Emitter<ChatState> emit) async {
    final conversation = state.conversation;
    if (conversation == null || event.body.trim().isEmpty || state.isSending) {
      return;
    }
    emit(state.copyWith(isSending: true, clearError: true));
    final result = await _repository.sendText(
      conversation.id,
      event.body.trim(),
      replyToMessageId: event.replyToMessageId,
    );
    if (!_open(emit)) return;
    result.when(
      success: (message) => _afterSent(emit, message),
      failure: (error) {
        emit(
          state.copyWith(
            isSending: false,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _onSendMedia(
    ChatSendMedia event,
    Emitter<ChatState> emit,
  ) async {
    final conversation = state.conversation;
    if (conversation == null || state.isSending) return;
    emit(state.copyWith(isSending: true, clearError: true));
    final result = await _repository.sendMedia(
      conversation.id,
      event.path,
      event.fileName,
      type: event.type,
      durationSeconds: event.durationSeconds,
      replyToMessageId: event.replyToMessageId,
      body: event.body,
    );
    if (!_open(emit)) return;
    result.when(
      success: (message) => _afterSent(emit, message),
      failure: (error) {
        emit(
          state.copyWith(
            isSending: false,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _onSendLocation(
    ChatSendLocation event,
    Emitter<ChatState> emit,
  ) async {
    final conversation = state.conversation;
    if (conversation == null || state.isSending) return;
    emit(state.copyWith(isSending: true, clearError: true));
    final metadata =
        '{"latitude":${event.latitude},"longitude":${event.longitude}'
        '${event.label != null ? ',"label":"${event.label!.replaceAll('"', r'\"')}"' : ''}'
        '}';
    final result = await _repository.sendTypedMessage(
      conversation.id,
      messageType: 'Location',
      body: event.label ?? 'Ubicacion compartida',
      metadataJson: metadata,
    );
    if (!_open(emit)) return;
    result.when(
      success: (message) => _afterSent(emit, message),
      failure: (error) {
        emit(
          state.copyWith(
            isSending: false,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _onToggleReaction(
    ChatToggleReaction event,
    Emitter<ChatState> emit,
  ) async {
    final conversation = state.conversation;
    if (conversation == null) return;
    final updated = [
      for (final message in state.messages)
        if (message.id == event.messageId)
          message.withToggledReaction(event.emoji)
        else
          message,
    ];
    emit(state.copyWith(messages: updated));
    final result = await _repository.toggleReaction(
      conversationId: conversation.id,
      messageId: event.messageId,
      emoji: event.emoji,
    );
    if (!_open(emit)) return;
    result.when(
      success: (_) {},
      failure: (error) => emit(
        state.copyWith(errorMessage: UserErrorMessage.from(error)),
      ),
    );
  }

  Future<void> _onReport(ChatReport event, Emitter<ChatState> emit) async {
    final result = await _repository.reportConversation(
      conversationId: event.conversationId,
      reason: event.reason,
    );
    if (!_open(emit)) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          notice: 'Recibimos tu reporte. Gracias.',
          noticeSeq: state.noticeSeq + 1,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(errorMessage: UserErrorMessage.from(error)),
      ),
    );
  }

  Future<void> _onShareCurrentLocation(
    ChatShareCurrentLocation event,
    Emitter<ChatState> emit,
  ) async {
    try {
      final location = await getIt<LocationService>().currentLocation();
      if (!_open(emit)) return;
      await _onSendLocation(
        ChatSendLocation(
          latitude: location.latitude,
          longitude: location.longitude,
        ),
        emit,
      );
    } catch (_) {
      if (!_open(emit)) return;
      emit(
        state.copyWith(errorMessage: 'No pudimos obtener tu ubicacion.'),
      );
    }
  }

  void _onClearSafetyWarning(
    ChatClearSafetyWarning event,
    Emitter<ChatState> emit,
  ) => emit(state.copyWith(clearSafetyWarning: true));

  Future<void> _onLoadPeerNotice(
    ChatLoadPeerNotice event,
    Emitter<ChatState> emit,
  ) async {
    final peerUserId = event.peerUserId;
    if (peerUserId == null || peerUserId <= 0) return;
    if (!getIt.isRegistered<IdentityTrustRepository>()) return;
    final result = await getIt<IdentityTrustRepository>().peerSecurity(
      peerUserId,
    );
    if (!_open(emit)) return;
    result.when(
      success: (notice) {
        if (!notice.shouldShow) return;
        emit(
          state.copyWith(
            peerSecurityLevel: notice.level,
            peerSecurityMessage: notice.message,
          ),
        );
      },
      failure: (_) {},
    );
  }

  void _afterSent(Emitter<ChatState> emit, ChatMessage message) {
    if (!_open(emit)) return;
    emit(
      state.copyWith(
        messages: [message, ...state.messages],
        isSending: false,
        safetyWarning: message.safetyWarning,
      ),
    );
    if (getIt.isRegistered<NotificationsSync>()) {
      getIt<NotificationsSync>().notifyInboxMayHaveChanged();
    }
  }
}
