import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/repositories/delivery_repository.dart';
import 'delivery_chat_event.dart';
import 'delivery_chat_state.dart';

export 'delivery_chat_event.dart';
export 'delivery_chat_state.dart';

class DeliveryChatBloc extends Bloc<DeliveryChatEvent, DeliveryChatState> {
  DeliveryChatBloc(this._repository) : super(const DeliveryChatState()) {
    on<DeliveryChatListStarted>(_onList, transformer: restartable());
    on<DeliveryChatMessagesStarted>(_onMessages, transformer: restartable());
    on<DeliveryChatLoadMore>(_onLoadMore, transformer: droppable());
    on<DeliveryChatSend>(_onSend, transformer: droppable());
  }

  final DeliveryRepository _repository;
  int _noticeNonce = 0;

  Future<void> _onList(
    DeliveryChatListStarted event,
    Emitter<DeliveryChatState> emit,
  ) async {
    try {
      if (event.showLoading) {
        emit(state.copyWith(loading: true, clearError: true));
      }
      final result = await _repository.conversations();
      if (isClosed || emit.isDone) return;
      result.when(
        success: (items) => emit(
          state.copyWith(
            loading: false,
            clearError: true,
            conversations: items
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList(),
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            loading: false,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      if (event.completer != null && !event.completer!.isCompleted) {
        event.completer!.complete();
      }
    }
  }

  Future<void> _onMessages(
    DeliveryChatMessagesStarted event,
    Emitter<DeliveryChatState> emit,
  ) async {
    unawaited(_repository.markRead(event.conversationId));
    await _loadMessages(event.conversationId, page: 1, emit: emit);
  }

  Future<void> _onLoadMore(
    DeliveryChatLoadMore event,
    Emitter<DeliveryChatState> emit,
  ) async {
    if (state.loading || !state.hasMore) return;
    emit(state.copyWith(loading: true));
    await _loadMessages(event.conversationId, page: state.page + 1, emit: emit);
  }

  Future<void> _loadMessages(
    String conversationId, {
    required int page,
    required Emitter<DeliveryChatState> emit,
  }) async {
    final result = await _repository.messages(conversationId, page: page);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) {
        final mapped = items
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
            .reversed
            .toList();
        emit(
          state.copyWith(
            messages: page == 1 ? mapped : [...state.messages, ...mapped],
            page: page,
            hasMore: items.length == 50,
            loading: false,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          notice: UserErrorMessage.from(error),
          noticeNonce: ++_noticeNonce,
        ),
      ),
    );
  }

  Future<void> _onSend(
    DeliveryChatSend event,
    Emitter<DeliveryChatState> emit,
  ) async {
    final body = event.body.trim();
    if (state.sending || body.isEmpty) return;
    emit(state.copyWith(sending: true));
    final result = await _repository.sendMessage(event.conversationId, body);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (message) => emit(
        state.copyWith(sending: false, messages: [message, ...state.messages]),
      ),
      failure: (error) => emit(
        state.copyWith(
          sending: false,
          notice: UserErrorMessage.from(error),
          noticeNonce: ++_noticeNonce,
        ),
      ),
    );
  }
}
