import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../chat/domain/entities/chat_conversation.dart';
import '../../../chat/domain/repositories/chat_repository.dart';

sealed class MovieShareEvent {
  const MovieShareEvent();
}

final class MovieShareStarted extends MovieShareEvent {
  const MovieShareStarted();
}

final class MovieShareSubmit extends MovieShareEvent {
  const MovieShareSubmit({
    required this.movieId,
    required this.conversationId,
    required this.message,
  });

  final String movieId;
  final String conversationId;
  final String message;
}

class MovieShareState {
  const MovieShareState({
    this.loading = true,
    this.conversations = const [],
    this.sharingId,
    this.errorMessage,
    this.shared = false,
  });

  final bool loading;
  final List<ChatConversation> conversations;
  final String? sharingId;
  final String? errorMessage;
  final bool shared;

  MovieShareState copyWith({
    bool? loading,
    List<ChatConversation>? conversations,
    String? sharingId,
    String? errorMessage,
    bool? shared,
    bool clearSharing = false,
    bool clearError = false,
  }) {
    return MovieShareState(
      loading: loading ?? this.loading,
      conversations: conversations ?? this.conversations,
      sharingId: clearSharing ? null : sharingId ?? this.sharingId,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      shared: shared ?? this.shared,
    );
  }
}

class MovieShareBloc extends Bloc<MovieShareEvent, MovieShareState> {
  MovieShareBloc(this._repository) : super(const MovieShareState()) {
    on<MovieShareStarted>(_onStarted);
    on<MovieShareSubmit>(_onSubmit, transformer: droppable());
  }

  final ChatRepository _repository;

  Future<void> _onStarted(
    MovieShareStarted event,
    Emitter<MovieShareState> emit,
  ) async {
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _repository.conversations();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          loading: false,
          conversations: items.where((item) => item.canSend).toList(),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onSubmit(
    MovieShareSubmit event,
    Emitter<MovieShareState> emit,
  ) async {
    emit(
      state.copyWith(sharingId: event.conversationId, clearError: true),
    );
    final result = await _repository.shareMovie(
      movieId: event.movieId,
      conversationId: event.conversationId,
      message: event.message,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(state.copyWith(shared: true, clearSharing: true)),
      failure: (error) => emit(
        state.copyWith(
          clearSharing: true,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }
}
