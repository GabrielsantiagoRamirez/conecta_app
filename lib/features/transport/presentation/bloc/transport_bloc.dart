import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/transport_repository.dart';

sealed class TransportEvent {
  const TransportEvent();
}

final class TransportStarted extends TransportEvent {
  const TransportStarted();
}

final class TransportCreateCard extends TransportEvent {
  const TransportCreateCard();
}

final class TransportValidate extends TransportEvent {
  const TransportValidate(this.cardId);

  final String cardId;
}

enum TransportStatus { initial, loading, loaded, failure }

class TransportState {
  const TransportState({
    this.status = TransportStatus.initial,
    this.cards = const [],
    this.discounts = const [],
    this.creating = false,
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
    this.validation,
  });

  final TransportStatus status;
  final List<TransportCard> cards;
  final List<Map<String, dynamic>> discounts;
  final bool creating;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;
  final Map<String, dynamic>? validation;

  TransportState copyWith({
    TransportStatus? status,
    List<TransportCard>? cards,
    List<Map<String, dynamic>>? discounts,
    bool? creating,
    String? errorMessage,
    String? notice,
    int? noticeSeq,
    Map<String, dynamic>? validation,
    bool clearError = false,
    bool clearValidation = false,
  }) {
    return TransportState(
      status: status ?? this.status,
      cards: cards ?? this.cards,
      discounts: discounts ?? this.discounts,
      creating: creating ?? this.creating,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
      validation: clearValidation ? null : validation ?? this.validation,
    );
  }
}

class TransportBloc extends Bloc<TransportEvent, TransportState> {
  TransportBloc(this._repository) : super(const TransportState()) {
    on<TransportStarted>(_onLoad);
    on<TransportCreateCard>(_onCreate, transformer: droppable());
    on<TransportValidate>(_onValidate, transformer: droppable());
  }

  final TransportRepository _repository;

  Future<void> _onLoad(
    TransportStarted event,
    Emitter<TransportState> emit,
  ) async {
    emit(state.copyWith(status: TransportStatus.loading, clearError: true));
    final cards = await _repository.cards();
    final discounts = await _repository.discounts();
    if (isClosed || emit.isDone) return;
    final cardItems = cards.when(
      success: (value) => value,
      failure: (_) => const <TransportCard>[],
    );
    final discountItems = discounts.when(
      success: (value) => value,
      failure: (_) => const <Map<String, dynamic>>[],
    );
    emit(
      state.copyWith(
        status: TransportStatus.loaded,
        cards: cardItems,
        discounts: discountItems,
        clearError: true,
        clearValidation: true,
      ),
    );
  }

  Future<void> _onCreate(
    TransportCreateCard event,
    Emitter<TransportState> emit,
  ) async {
    emit(state.copyWith(creating: true));
    final result = await _repository.createCard();
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(creating: false));
    result.when(
      success: (_) {
        emit(
          state.copyWith(
            notice: 'Tarjeta creada correctamente.',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
        add(const TransportStarted());
      },
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onValidate(
    TransportValidate event,
    Emitter<TransportState> emit,
  ) async {
    final result = await _repository.validate(event.cardId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(
        state.copyWith(validation: value, noticeSeq: state.noticeSeq + 1),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
