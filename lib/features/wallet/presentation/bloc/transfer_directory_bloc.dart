import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/entities/transfer_directory_entry.dart';
import '../../domain/repositories/wallet_repository.dart';

enum TransferDirectorySource { contacts, favorites, recent }

sealed class TransferDirectoryEvent {
  const TransferDirectoryEvent();
}

final class TransferDirectoryLoad extends TransferDirectoryEvent {
  const TransferDirectoryLoad(this.source);

  final TransferDirectorySource source;
}

final class TransferDirectoryToggle extends TransferDirectoryEvent {
  const TransferDirectoryToggle({
    required this.isFavorite,
    required this.removeUserId,
    this.addUserId,
    this.ciervoUserCode,
    this.username,
    this.reloadSource,
    this.announce = false,
  });

  final bool isFavorite;
  final String removeUserId;
  final String? addUserId;
  final String? ciervoUserCode;
  final String? username;
  final TransferDirectorySource? reloadSource;
  final bool announce;
}

enum TransferDirectoryStatus { idle, loading, loaded, failure }

class TransferDirectoryState {
  const TransferDirectoryState({
    this.status = TransferDirectoryStatus.idle,
    this.items = const [],
    this.errorMessage,
    this.successMessage,
    this.signal = 0,
    this.source,
  });

  final TransferDirectoryStatus status;
  final List<TransferDirectoryEntry> items;
  final String? errorMessage;
  final String? successMessage;
  final int signal;
  final TransferDirectorySource? source;

  bool get isLoading => status == TransferDirectoryStatus.loading;

  TransferDirectoryState copyWith({
    TransferDirectoryStatus? status,
    List<TransferDirectoryEntry>? items,
    String? errorMessage,
    String? successMessage,
    int? signal,
    TransferDirectorySource? source,
    bool clearError = false,
    bool clearSuccess = false,
  }) {
    return TransferDirectoryState(
      status: status ?? this.status,
      items: items ?? this.items,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      successMessage: clearSuccess
          ? null
          : successMessage ?? this.successMessage,
      signal: signal ?? this.signal,
      source: source ?? this.source,
    );
  }
}

class TransferDirectoryBloc
    extends Bloc<TransferDirectoryEvent, TransferDirectoryState> {
  TransferDirectoryBloc(this._repository)
    : super(const TransferDirectoryState()) {
    on<TransferDirectoryLoad>(_onLoad, transformer: restartable());
    on<TransferDirectoryToggle>(_onToggle, transformer: droppable());
  }

  final WalletRepository _repository;

  Future<void> _onLoad(
    TransferDirectoryLoad event,
    Emitter<TransferDirectoryState> emit,
  ) async {
    emit(
      state.copyWith(
        status: TransferDirectoryStatus.loading,
        source: event.source,
        clearError: true,
        clearSuccess: true,
      ),
    );
    final result = switch (event.source) {
      TransferDirectorySource.contacts => await _repository.transferContacts(),
      TransferDirectorySource.favorites =>
        await _repository.transferFavorites(),
      TransferDirectorySource.recent => await _repository.transferRecent(),
    };
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: TransferDirectoryStatus.loaded,
          items: items,
          source: event.source,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: TransferDirectoryStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          items: const [],
          source: event.source,
        ),
      ),
    );
  }

  Future<void> _onToggle(
    TransferDirectoryToggle event,
    Emitter<TransferDirectoryState> emit,
  ) async {
    final result = event.isFavorite
        ? await _repository.removeTransferFavorite(event.removeUserId)
        : await _repository.addTransferFavorite(
            targetUserId: event.addUserId,
            targetCiervoUserCode: event.ciervoUserCode,
            targetUsername: event.username,
          );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) {
        final message = event.announce
            ? (event.isFavorite
                  ? 'Quitado de favoritos.'
                  : 'Agregado a favoritos.')
            : null;
        emit(
          state.copyWith(
            successMessage: message,
            clearError: true,
            clearSuccess: message == null,
            signal: state.signal + 1,
          ),
        );
        final source = event.reloadSource;
        if (source != null && !isClosed) {
          add(TransferDirectoryLoad(source));
        }
      },
      failure: (error) => emit(
        state.copyWith(
          errorMessage: UserErrorMessage.from(error),
          clearSuccess: true,
          signal: state.signal + 1,
        ),
      ),
    );
  }
}
