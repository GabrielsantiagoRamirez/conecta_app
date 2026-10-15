import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/family_payment_card.dart';
import '../../domain/entities/kid_parental_rules.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class KidPaymentSourceEvent {
  const KidPaymentSourceEvent();
}

final class KidPaymentSourceLoad extends KidPaymentSourceEvent {
  const KidPaymentSourceLoad();
}

final class KidPaymentSourceSaveRequested extends KidPaymentSourceEvent {
  const KidPaymentSourceSaveRequested(this.source);

  final KidPaymentSource source;
}

enum KidPaymentSourceStatus { initial, loading, ready, failure }

class KidPaymentSourceState {
  const KidPaymentSourceState({
    this.status = KidPaymentSourceStatus.initial,
    this.cards = const [],
    this.source = const KidPaymentSource(),
    this.saving = false,
    this.formNonce = 0,
    this.errorMessage,
    this.notice,
    this.noticeNonce = 0,
  });

  final KidPaymentSourceStatus status;
  final List<FamilyPaymentCard> cards;
  final KidPaymentSource source;
  final bool saving;
  final int formNonce;
  final String? errorMessage;
  final String? notice;
  final int noticeNonce;

  KidPaymentSourceState copyWith({
    KidPaymentSourceStatus? status,
    List<FamilyPaymentCard>? cards,
    KidPaymentSource? source,
    bool? saving,
    int? formNonce,
    String? errorMessage,
    String? notice,
    int? noticeNonce,
    bool clearError = false,
  }) {
    return KidPaymentSourceState(
      status: status ?? this.status,
      cards: cards ?? this.cards,
      source: source ?? this.source,
      saving: saving ?? this.saving,
      formNonce: formNonce ?? this.formNonce,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: notice ?? this.notice,
      noticeNonce: noticeNonce ?? this.noticeNonce,
    );
  }
}

class KidPaymentSourceBloc
    extends Bloc<KidPaymentSourceEvent, KidPaymentSourceState> {
  KidPaymentSourceBloc(this._repository, this.kidId)
    : super(const KidPaymentSourceState()) {
    on<KidPaymentSourceLoad>(_onLoad, transformer: restartable());
    on<KidPaymentSourceSaveRequested>(_onSave, transformer: droppable());
  }

  final FamilyPaymentsRepository _repository;
  final String kidId;

  Future<void> _onLoad(
    KidPaymentSourceLoad event,
    Emitter<KidPaymentSourceState> emit,
  ) async {
    emit(
      state.copyWith(
        status: KidPaymentSourceStatus.loading,
        saving: false,
        clearError: true,
      ),
    );
    final cardsResult = await _repository.listCards();
    if (isClosed || emit.isDone) return;
    final sourceResult = await _repository.kidPaymentSource(kidId);
    if (isClosed || emit.isDone) return;

    String? message;
    var cards = const <FamilyPaymentCard>[];
    KidPaymentSource? source;
    switch (cardsResult) {
      case Success(:final value):
        cards = value.where((card) => card.isActive).toList();
      case Failure(:final error):
        message = UserErrorMessage.from(error);
    }
    switch (sourceResult) {
      case Success(:final value):
        source = value;
      case Failure(:final error):
        message ??= UserErrorMessage.from(error);
    }
    if (message != null) {
      emit(
        state.copyWith(
          status: KidPaymentSourceStatus.failure,
          errorMessage: message,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        status: KidPaymentSourceStatus.ready,
        cards: cards,
        source: source ?? const KidPaymentSource(),
        formNonce: state.formNonce + 1,
      ),
    );
  }

  Future<void> _onSave(
    KidPaymentSourceSaveRequested event,
    Emitter<KidPaymentSourceState> emit,
  ) async {
    emit(state.copyWith(saving: true));
    final result = await _repository.saveKidPaymentSource(
      kidId: kidId,
      source: event.source,
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            saving: false,
            source: value,
            notice: 'Fuente de pago actualizada.',
            noticeNonce: state.noticeNonce + 1,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            saving: false,
            notice: UserErrorMessage.from(error),
            noticeNonce: state.noticeNonce + 1,
          ),
        );
    }
  }
}
