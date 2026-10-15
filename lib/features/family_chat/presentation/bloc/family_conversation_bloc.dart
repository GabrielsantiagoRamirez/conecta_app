import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/session/auth_token_claims.dart';
import '../../../../core/session/session_manager.dart';
import '../../../chat/domain/entities/chat_button.dart';
import '../../../chat/domain/entities/chat_message.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../data/family_chat_repository.dart';

sealed class FamilyConversationEvent {
  const FamilyConversationEvent();
}

final class FamilyConversationStarted extends FamilyConversationEvent {
  const FamilyConversationStarted(this.conversationId);

  final String conversationId;
}

final class FamilyConversationSendText extends FamilyConversationEvent {
  const FamilyConversationSendText({required this.body, this.replyToMessageId});

  final String body;
  final String? replyToMessageId;
}

final class FamilyConversationSendMedia extends FamilyConversationEvent {
  const FamilyConversationSendMedia({
    required this.path,
    required this.fileName,
    required this.type,
    this.durationSeconds,
    this.replyToMessageId,
  });

  final String path;
  final String fileName;
  final String type;
  final int? durationSeconds;
  final String? replyToMessageId;
}

final class FamilyConversationSendLocation extends FamilyConversationEvent {
  const FamilyConversationSendLocation();
}

final class FamilyConversationToggleReaction extends FamilyConversationEvent {
  const FamilyConversationToggleReaction({
    required this.messageId,
    required this.emoji,
  });

  final String messageId;
  final String emoji;
}

enum FamilyConversationStatus { initial, loading, loaded, failure }

class FamilyConversationState {
  const FamilyConversationState({
    this.status = FamilyConversationStatus.initial,
    this.messages = const [],
    this.chatButtons = const [],
    this.sending = false,
    this.isKidSession = false,
    this.errorMessage,
    this.failure,
    this.validationMessage,
    this.noticeSeq = 0,
    this.conversationId = '',
  });

  final FamilyConversationStatus status;
  final List<ChatMessage> messages;
  final List<ChatButton> chatButtons;
  final bool sending;
  final bool isKidSession;
  final String? errorMessage;
  final Object? failure;
  final String? validationMessage;
  final int noticeSeq;
  final String conversationId;

  FamilyConversationState copyWith({
    FamilyConversationStatus? status,
    List<ChatMessage>? messages,
    List<ChatButton>? chatButtons,
    bool? sending,
    bool? isKidSession,
    String? errorMessage,
    Object? failure,
    String? validationMessage,
    int? noticeSeq,
    String? conversationId,
    bool clearError = false,
    bool clearValidation = false,
  }) {
    return FamilyConversationState(
      status: status ?? this.status,
      messages: messages ?? this.messages,
      chatButtons: chatButtons ?? this.chatButtons,
      sending: sending ?? this.sending,
      isKidSession: isKidSession ?? this.isKidSession,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      failure: clearError ? null : failure ?? this.failure,
      validationMessage: clearValidation
          ? null
          : validationMessage ?? this.validationMessage,
      noticeSeq: noticeSeq ?? this.noticeSeq,
      conversationId: conversationId ?? this.conversationId,
    );
  }
}

class FamilyConversationBloc
    extends Bloc<FamilyConversationEvent, FamilyConversationState> {
  FamilyConversationBloc(this._repository, this._chat)
    : super(const FamilyConversationState()) {
    on<FamilyConversationStarted>(_onOpen);
    on<FamilyConversationSendText>(_onText, transformer: droppable());
    on<FamilyConversationSendMedia>(_onMedia, transformer: droppable());
    on<FamilyConversationSendLocation>(_onLocation, transformer: droppable());
    on<FamilyConversationToggleReaction>(_onReaction);
  }

  final FamilyChatRepository _repository;
  final ChatRepository _chat;

  Future<void> _onOpen(
    FamilyConversationStarted event,
    Emitter<FamilyConversationState> emit,
  ) async {
    emit(
      state.copyWith(
        status: FamilyConversationStatus.loading,
        conversationId: event.conversationId,
        clearError: true,
      ),
    );
    final token = await getIt<SessionManager>().accessToken();
    final isKid =
        token != null && AuthTokenClaims.fromJwt(token).routeKind == 'Kid';
    await _repository.markRead(event.conversationId);
    final messagesResult = await _repository.messages(event.conversationId);
    final buttonsResult = await _chat.buttons();
    if (isClosed || emit.isDone) return;
    final buttons = buttonsResult.when(
      success: (value) => value,
      failure: (_) => state.chatButtons,
    );
    messagesResult.when(
      success: (messages) => emit(
        state.copyWith(
          status: FamilyConversationStatus.loaded,
          messages: messages,
          chatButtons: buttons,
          isKidSession: isKid,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: FamilyConversationStatus.failure,
          chatButtons: buttons,
          isKidSession: isKid,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onText(
    FamilyConversationSendText event,
    Emitter<FamilyConversationState> emit,
  ) async {
    if (event.body.trim().isEmpty || state.sending) return;
    emit(state.copyWith(sending: true));
    final result = await _repository.sendText(
      state.conversationId,
      event.body.trim(),
      replyToMessageId: event.replyToMessageId,
    );
    if (isClosed || emit.isDone) return;
    _acceptMessage(result, emit);
  }

  Future<void> _onMedia(
    FamilyConversationSendMedia event,
    Emitter<FamilyConversationState> emit,
  ) async {
    emit(state.copyWith(sending: true, clearValidation: true));
    final result = await _repository.sendMedia(
      state.conversationId,
      path: event.path,
      fileName: event.fileName,
      type: event.type,
      durationSeconds: event.durationSeconds,
      replyToMessageId: event.replyToMessageId,
    );
    if (isClosed || emit.isDone) return;
    _acceptMessage(result, emit);
  }

  Future<void> _onLocation(
    FamilyConversationSendLocation event,
    Emitter<FamilyConversationState> emit,
  ) async {
    emit(state.copyWith(sending: true));
    try {
      final location = await getIt<LocationService>().currentLocation();
      final result = await _repository.sendLocation(
        state.conversationId,
        latitude: location.latitude,
        longitude: location.longitude,
      );
      if (isClosed || emit.isDone) return;
      _acceptMessage(result, emit);
    } catch (_) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          sending: false,
          validationMessage: 'No pudimos obtener tu ubicación.',
          noticeSeq: state.noticeSeq + 1,
        ),
      );
    }
  }

  void _acceptMessage(dynamic result, Emitter<FamilyConversationState> emit) {
    result.when(
      success: (ChatMessage message) => emit(
        state.copyWith(
          messages: [message, ...state.messages],
          sending: false,
        ),
      ),
      failure: (Object error) => emit(
        state.copyWith(
          sending: false,
          failure: error,
          errorMessage: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onReaction(
    FamilyConversationToggleReaction event,
    Emitter<FamilyConversationState> emit,
  ) async {
    emit(
      state.copyWith(
        messages: [
          for (final item in state.messages)
            if (item.id == event.messageId)
              item.withToggledReaction(event.emoji)
            else
              item,
        ],
      ),
    );
    final result = await _chat.toggleReaction(
      conversationId: state.conversationId,
      messageId: event.messageId,
      emoji: event.emoji,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) {},
      failure: (error) => emit(
        state.copyWith(
          failure: error,
          errorMessage: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
