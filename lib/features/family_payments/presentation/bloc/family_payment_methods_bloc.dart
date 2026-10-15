import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../domain/repositories/family_payments_repository.dart';
import 'family_payment_methods_event.dart';
import 'family_payment_methods_state.dart';

export 'family_payment_methods_event.dart';

class FamilyPaymentMethodsBloc
    extends Bloc<FamilyPaymentMethodsEvent, FamilyPaymentMethodsState> {
  FamilyPaymentMethodsBloc(this._repository)
    : super(const FamilyPaymentMethodsState()) {
    on<FamilyPaymentMethodsLoad>(_onLoad);
    on<FamilyPaymentMethodsDeleteCard>(_onDeleteCard, transformer: droppable());
    on<FamilyPaymentMethodsSetPrimary>(_onSetPrimary, transformer: droppable());
    on<FamilyPaymentMethodsSetBackup>(_onSetBackup, transformer: droppable());
    on<FamilyPaymentMethodsFreeze>(_onFreeze, transformer: droppable());
    on<FamilyPaymentMethodsUnfreeze>(_onUnfreeze, transformer: droppable());
    on<FamilyPaymentMethodsUpdateAlias>(
      _onUpdateAlias,
      transformer: droppable(),
    );
    on<FamilyPaymentMethodsAddCard>(_onAddCard, transformer: droppable());
    on<FamilyPaymentMethodsVerifyCard>(_onVerifyCard, transformer: droppable());
  }

  final FamilyPaymentsRepository _repository;

  Future<void> run(FamilyPaymentMethodsEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<T> runFor<T>(FamilyPaymentMethodsEvent event) async {
    add(event);
    final value = await event.completer.future;
    return value as T;
  }

  Future<void> _onLoad(
    FamilyPaymentMethodsLoad event,
    Emitter<FamilyPaymentMethodsState> emit,
  ) async {
    try {
      await _load(emit);
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onDeleteCard(
    FamilyPaymentMethodsDeleteCard event,
    Emitter<FamilyPaymentMethodsState> emit,
  ) async {
    try {
      await _mutate(
        emit,
        cardId: event.cardId,
        successMessage: 'Tarjeta eliminada.',
        action: () => _repository.deleteCard(event.cardId),
      );
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onSetPrimary(
    FamilyPaymentMethodsSetPrimary event,
    Emitter<FamilyPaymentMethodsState> emit,
  ) async {
    try {
      await _mutate(
        emit,
        cardId: event.cardId,
        successMessage: 'Tarjeta principal actualizada.',
        action: () => _repository.setPrimaryCard(event.cardId),
      );
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onSetBackup(
    FamilyPaymentMethodsSetBackup event,
    Emitter<FamilyPaymentMethodsState> emit,
  ) async {
    try {
      await _mutate(
        emit,
        cardId: event.cardId,
        successMessage: 'Tarjeta de respaldo actualizada.',
        action: () => _repository.setBackupCard(event.cardId),
      );
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onFreeze(
    FamilyPaymentMethodsFreeze event,
    Emitter<FamilyPaymentMethodsState> emit,
  ) async {
    try {
      await _mutate(
        emit,
        cardId: event.cardId,
        successMessage: 'Tarjeta congelada.',
        action: () =>
            _repository.freezeCard(event.cardId, reason: event.reason),
      );
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onUnfreeze(
    FamilyPaymentMethodsUnfreeze event,
    Emitter<FamilyPaymentMethodsState> emit,
  ) async {
    try {
      await _mutate(
        emit,
        cardId: event.cardId,
        successMessage: 'Tarjeta descongelada.',
        action: () => _repository.unfreezeCard(event.cardId),
      );
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onUpdateAlias(
    FamilyPaymentMethodsUpdateAlias event,
    Emitter<FamilyPaymentMethodsState> emit,
  ) async {
    var ok = false;
    try {
      emit(state.copyWith(actionCardId: event.cardId, clearMessages: true));
      final result = await _repository.updateCardAlias(
        cardId: event.cardId,
        alias: event.alias,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          emit(
            state.copyWith(
              successMessage: 'Alias actualizado.',
              actionCardId: null,
            ),
          );
          if (isClosed || emit.isDone) return;
          await _load(emit);
          ok = true;
        case Failure(:final error):
          emit(
            state.copyWith(
              errorMessage: UserErrorMessage.from(error),
              actionCardId: null,
            ),
          );
      }
    } finally {
      _finish(event, ok);
    }
  }

  Future<void> _onAddCard(
    FamilyPaymentMethodsAddCard event,
    Emitter<FamilyPaymentMethodsState> emit,
  ) async {
    try {
      final result = await _repository.addCard(
        cardToken: event.cardToken,
        brand: event.brand,
        last4: event.last4,
        expiryMonth: event.expiryMonth,
        expiryYear: event.expiryYear,
        holderName: event.holderName,
        alias: event.alias,
        idempotencyKey: IdempotencyKey.generate('family-card'),
      );
      if (isClosed || emit.isDone) return;

      late final AddCardFlowResult flow;
      result.when(
        success: (payload) {
          flow = AddCardFlowResult(
            cardId: payload.card.id,
            requires3ds: payload.requires3ds,
            verificationUrl: payload.verificationUrl,
            status: payload.card.status,
          );
        },
        failure: (error) => throw UserErrorMessage.from(error),
      );

      final aliasText = event.alias?.trim();
      if (aliasText != null && aliasText.isNotEmpty && flow.cardId.isNotEmpty) {
        await _repository.updateCardAlias(
          cardId: flow.cardId,
          alias: aliasText,
        );
        if (isClosed || emit.isDone) return;
      }

      _finish(event, flow);
    } catch (error, stackTrace) {
      if (!event.completer.isCompleted) {
        event.completer.completeError(error, stackTrace);
      }
    } finally {
      if (!event.completer.isCompleted) {
        event.completer.completeError(
          StateError('FamilyPaymentMethodsBloc closed'),
        );
      }
    }
  }

  Future<void> _onVerifyCard(
    FamilyPaymentMethodsVerifyCard event,
    Emitter<FamilyPaymentMethodsState> emit,
  ) async {
    var ok = false;
    try {
      final result = await _repository.verifyCard(event.cardId);
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          await _load(emit);
          if (isClosed || emit.isDone) return;
          ok = true;
        case Failure(:final error):
          emit(state.copyWith(errorMessage: UserErrorMessage.from(error)));
      }
    } finally {
      _finish(event, ok);
    }
  }

  Future<void> _mutate<T>(
    Emitter<FamilyPaymentMethodsState> emit, {
    required String cardId,
    required String successMessage,
    required Future<Result<T>> Function() action,
  }) async {
    emit(state.copyWith(actionCardId: cardId, clearMessages: true));
    final result = await action();
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success():
        emit(
          state.copyWith(successMessage: successMessage, actionCardId: null),
        );
        if (isClosed || emit.isDone) return;
        await _load(emit);
      case Failure(:final error):
        emit(
          state.copyWith(
            errorMessage: UserErrorMessage.from(error),
            actionCardId: null,
          ),
        );
    }
  }

  Future<void> _load(Emitter<FamilyPaymentMethodsState> emit) async {
    emit(
      state.copyWith(
        status: FamilyPaymentMethodsStatus.loading,
        clearMessages: true,
      ),
    );
    final result = await _repository.listCards();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (cards) => emit(
        state.copyWith(
          status: FamilyPaymentMethodsStatus.success,
          cards: cards,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: FamilyPaymentMethodsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _finish(FamilyPaymentMethodsEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}

class AddCardFlowResult {
  const AddCardFlowResult({
    required this.cardId,
    required this.requires3ds,
    this.verificationUrl,
    this.status = '',
  });

  final String cardId;
  final bool requires3ds;
  final String? verificationUrl;
  final String status;

  bool get isAlreadyActive {
    final normalized = status.toLowerCase().replaceAll('_', '');
    return normalized == 'active' ||
        (!requires3ds && !normalized.contains('pending'));
  }
}
