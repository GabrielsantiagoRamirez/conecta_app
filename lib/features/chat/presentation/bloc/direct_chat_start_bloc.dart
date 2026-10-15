import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../friends/data/friends_repository.dart';
import '../../../identity/data/identity_trust_repository.dart';
import '../../domain/repositories/chat_repository.dart';

sealed class DirectChatStartEvent {
  const DirectChatStartEvent();
}

final class DirectChatStartRequested extends DirectChatStartEvent {
  const DirectChatStartRequested({
    required this.peerUserId,
    required this.requestIfNeeded,
  });

  final String peerUserId;
  final bool requestIfNeeded;
}

final class DirectChatCreateRequested extends DirectChatStartEvent {
  const DirectChatCreateRequested({required this.targetUserId});

  final String targetUserId;
}

class DirectChatStartState {
  const DirectChatStartState({
    this.done = false,
    this.seq = 0,
    this.conversationId,
    this.notice,
  });

  final bool done;
  final int seq;
  final String? conversationId;
  final String? notice;

  DirectChatStartState copyWith({
    bool? done,
    int? seq,
    String? conversationId,
    String? notice,
    bool clearConversation = false,
  }) => DirectChatStartState(
    done: done ?? this.done,
    seq: seq ?? this.seq,
    conversationId: clearConversation
        ? null
        : conversationId ?? this.conversationId,
    notice: notice ?? this.notice,
  );
}

class DirectChatStartBloc
    extends Bloc<DirectChatStartEvent, DirectChatStartState> {
  DirectChatStartBloc(this._chat, this._identity, this._friends)
    : super(const DirectChatStartState()) {
    on<DirectChatStartRequested>(_onStart, transformer: droppable());
    on<DirectChatCreateRequested>(_onCreate, transformer: droppable());
  }

  final ChatRepository _chat;
  final IdentityTrustRepository _identity;
  final FriendsRepository _friends;

  static DirectChatStartBloc create() => DirectChatStartBloc(
    getIt<ChatRepository>(),
    getIt<IdentityTrustRepository>(),
    getIt<FriendsRepository>(),
  );

  Future<void> _onCreate(
    DirectChatCreateRequested event,
    Emitter<DirectChatStartState> emit,
  ) async {
    final result = await _chat.createDirectConversation(
      targetUserId: event.targetUserId,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (conversation) => emit(
        state.copyWith(
          done: true,
          seq: state.seq + 1,
          conversationId: conversation.id,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          done: true,
          seq: state.seq + 1,
          notice: UserErrorMessage.from(error),
          clearConversation: true,
        ),
      ),
    );
  }

  Future<void> _onStart(
    DirectChatStartRequested event,
    Emitter<DirectChatStartState> emit,
  ) async {
    final id = int.tryParse(event.peerUserId);
    if (id == null || id <= 0) {
      emit(
        state.copyWith(
          done: true,
          seq: state.seq + 1,
          notice: 'No encontramos a esta persona.',
          clearConversation: true,
        ),
      );
      return;
    }

    final privacy = await _identity.privacyCheck(peerUserId: id);
    if (isClosed || emit.isDone) return;

    final check = privacy.when(success: (value) => value, failure: (_) => null);
    if (check == null) {
      final error = privacy.when(
        success: (_) => null,
        failure: (failure) => failure,
      );
      emit(
        state.copyWith(
          done: true,
          seq: state.seq + 1,
          notice: UserErrorMessage.from(error ?? 'No pudimos revisar la privacidad.'),
          clearConversation: true,
        ),
      );
      return;
    }

    if (check.isBlocked || check.needsRequest || !check.canMessage) {
      if (check.isBlocked || !event.requestIfNeeded) {
        emit(
          state.copyWith(
            done: true,
            seq: state.seq + 1,
            notice: check.userMessage,
            clearConversation: true,
          ),
        );
        return;
      }
      final add = await _friends.addFriend(userId: event.peerUserId);
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          done: true,
          seq: state.seq + 1,
          notice: add.when(
            success: (_) => check.userMessage,
            failure: (error) => UserErrorMessage.from(error),
          ),
          clearConversation: true,
        ),
      );
      return;
    }

    final chat = await _chat.createDirectConversation(
      targetUserId: event.peerUserId,
    );
    if (isClosed || emit.isDone) return;
    final conversationId = chat.when(
      success: (conversation) => conversation.id,
      failure: (_) => null,
    );
    if (conversationId != null) {
      emit(
        state.copyWith(
          done: true,
          seq: state.seq + 1,
          conversationId: conversationId,
        ),
      );
      return;
    }

    final error = chat.when(success: (_) => null, failure: (failure) => failure);
    final code = error is AppException ? error.code?.toUpperCase() : null;
    if (code == 'FRIENDSHIP_REQUIRED' && event.requestIfNeeded) {
      final add = await _friends.addFriend(userId: event.peerUserId);
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          done: true,
          seq: state.seq + 1,
          notice: add.when(
            success: (_) =>
                'Envía una solicitud de amistad. El chat se abre cuando acepte.',
            failure: (err) => UserErrorMessage.from(err),
          ),
          clearConversation: true,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        done: true,
        seq: state.seq + 1,
        notice: error == null ? null : UserErrorMessage.from(error),
        clearConversation: true,
      ),
    );
  }
}
