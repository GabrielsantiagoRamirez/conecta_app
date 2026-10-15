import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../family_payments/domain/entities/family_payment_card.dart';
import '../../domain/repositories/kids_repository.dart';
import '../utils/child_wallet_card_view.dart';

sealed class ChildPaymentMethodsEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class ChildPaymentMethodsStarted extends ChildPaymentMethodsEvent {}

final class ChildPaymentMethodsSave extends ChildPaymentMethodsEvent {
  ChildPaymentMethodsSave({required this.usePrimaryCard, this.cardId});

  final bool usePrimaryCard;
  final String? cardId;
}

enum ChildPaymentMethodsStatus { initial, loading, ready, failure }

class ChildPaymentMethodsState {
  const ChildPaymentMethodsState({
    this.status = ChildPaymentMethodsStatus.initial,
    this.saving = false,
    this.methods,
    this.virtualCards = const [],
    this.backupCards = const [],
    this.linkedCardId,
    this.usePrimary = true,
    this.errorMessage,
    this.actionMessage,
    this.effectId = 0,
  });

  final ChildPaymentMethodsStatus status;
  final bool saving;
  final Map<String, dynamic>? methods;
  final List<ChildWalletCardView> virtualCards;
  final List<FamilyPaymentCard> backupCards;
  final String? linkedCardId;
  final bool usePrimary;
  final String? errorMessage;
  final String? actionMessage;
  final int effectId;

  String? get hint {
    final raw = methods?['hint'] ?? methods?['setupHint'] ?? methods?['message'];
    final text = raw?.toString();
    if (text == null || text.trim().isEmpty) return null;
    return text;
  }

  ChildPaymentMethodsState copyWith({
    ChildPaymentMethodsStatus? status,
    bool? saving,
    Map<String, dynamic>? methods,
    List<ChildWalletCardView>? virtualCards,
    List<FamilyPaymentCard>? backupCards,
    String? linkedCardId,
    bool? usePrimary,
    String? errorMessage,
    bool clearError = false,
    String? actionMessage,
    bool clearAction = false,
    int? effectId,
  }) {
    return ChildPaymentMethodsState(
      status: status ?? this.status,
      saving: saving ?? this.saving,
      methods: methods ?? this.methods,
      virtualCards: virtualCards ?? this.virtualCards,
      backupCards: backupCards ?? this.backupCards,
      linkedCardId: linkedCardId ?? this.linkedCardId,
      usePrimary: usePrimary ?? this.usePrimary,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      actionMessage: clearAction ? null : actionMessage ?? this.actionMessage,
      effectId: effectId ?? this.effectId,
    );
  }
}

class ChildPaymentMethodsBloc
    extends Bloc<ChildPaymentMethodsEvent, ChildPaymentMethodsState> {
  ChildPaymentMethodsBloc(this._repository, {required this.childId})
    : super(const ChildPaymentMethodsState()) {
    on<ChildPaymentMethodsStarted>(_onStarted, transformer: restartable());
    on<ChildPaymentMethodsSave>(_onSave, transformer: droppable());
  }

  final KidsRepository _repository;
  final String childId;

  Future<void> run(ChildPaymentMethodsEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onStarted(
    ChildPaymentMethodsStarted event,
    Emitter<ChildPaymentMethodsState> emit,
  ) async {
    try {
      await _load(emit);
    } finally {
      _finish(event);
    }
  }

  Future<void> _onSave(
    ChildPaymentMethodsSave event,
    Emitter<ChildPaymentMethodsState> emit,
  ) async {
    try {
      emit(state.copyWith(saving: true, clearAction: true));
      final result = await _repository.saveChildPaymentSource(
        childId: childId,
        cardId: event.usePrimaryCard ? null : event.cardId,
        usePrimaryCard: event.usePrimaryCard,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          emit(
            state.copyWith(
              saving: false,
              actionMessage: 'Tarjeta del tutor vinculada.',
              effectId: state.effectId + 1,
            ),
          );
          if (isClosed || emit.isDone) return;
          await _load(emit);
        case Failure(:final error):
          emit(
            state.copyWith(
              saving: false,
              actionMessage: UserErrorMessage.from(error),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _load(Emitter<ChildPaymentMethodsState> emit) async {
    emit(
      state.copyWith(
        status: ChildPaymentMethodsStatus.loading,
        saving: false,
        clearError: true,
      ),
    );
    final methods = await _repository.childPaymentMethods(childId);
    if (isClosed || emit.isDone) return;
    final cards = await _repository.childWalletCards(childId);
    if (isClosed || emit.isDone) return;

    String? error;
    Map<String, dynamic>? status;
    methods.when(
      success: (data) => status = data,
      failure: (e) => error = UserErrorMessage.from(e),
    );
    var virtual = <ChildWalletCardView>[];
    cards.when(
      success: (items) => virtual = ChildWalletCardView.listFrom(items),
      failure: (e) => error ??= UserErrorMessage.from(e),
    );
    final linkedRaw =
        status?['linkedCardId'] ??
        status?['paymentSourceCardId'] ??
        status?['cardId'];
    emit(
      ChildPaymentMethodsState(
        status: status == null && error != null
            ? ChildPaymentMethodsStatus.failure
            : ChildPaymentMethodsStatus.ready,
        methods: status,
        virtualCards: virtual,
        backupCards: _backupCards(status),
        linkedCardId: linkedRaw?.toString(),
        usePrimary: status?['usePrimaryCard'] != false,
        errorMessage: error,
        effectId: state.effectId,
      ),
    );
  }

  void _finish(ChildPaymentMethodsEvent event) {
    if (!event.completer.isCompleted) event.completer.complete(null);
  }
}

List<FamilyPaymentCard> _backupCards(Map<String, dynamic>? status) {
  final raw =
      status?['parentBackupCards'] ??
      status?['backupCards'] ??
      status?['familyCards'];
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((item) {
        final map = Map<String, dynamic>.from(item);
        return FamilyPaymentCard(
          id: '${map['id'] ?? map['cardId'] ?? ''}',
          brand: '${map['brand'] ?? ''}',
          lastFour: '${map['lastFour'] ?? map['last4'] ?? ''}',
          status: '${map['status'] ?? 'active'}',
          isPrimary: map['isPrimary'] == true,
          isBackup: map['isBackup'] == true,
          expirationMonth: '${map['expirationMonth'] ?? ''}',
          expirationYear: '${map['expirationYear'] ?? ''}',
          alias: '${map['alias'] ?? map['displayName'] ?? ''}',
          isFrozen: map['isFrozen'] == true,
        );
      })
      .where((card) => card.id.isNotEmpty)
      .toList();
}
