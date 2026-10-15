import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/repositories/kids_repository.dart';
import '../utils/child_wallet_card_view.dart';

sealed class ChildWalletEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class ChildWalletStarted extends ChildWalletEvent {}

final class ChildWalletRecharge extends ChildWalletEvent {
  ChildWalletRecharge({
    required this.cardId,
    required this.amount,
    required this.currency,
  });

  final String cardId;
  final double amount;
  final String currency;
}

final class ChildWalletCreateCard extends ChildWalletEvent {
  ChildWalletCreateCard({required this.displayName, required this.currency});

  final String displayName;
  final String currency;
}

enum ChildWalletStatus { initial, loading, ready, failure }

class ChildWalletState {
  const ChildWalletState({
    this.status = ChildWalletStatus.initial,
    this.wallet,
    this.cards = const [],
    this.history = const [],
    this.childName = 'Menor',
    this.paymentHint,
    this.errorMessage,
    this.creatingCard = false,
    this.highlightCardId,
    this.actionMessage,
    this.effectId = 0,
  });

  final ChildWalletStatus status;
  final Map<String, dynamic>? wallet;
  final List<ChildWalletCardView> cards;
  final List<Map<String, dynamic>> history;
  final String childName;
  final String? paymentHint;
  final String? errorMessage;
  final bool creatingCard;
  final String? highlightCardId;
  final String? actionMessage;
  final int effectId;

  String get currency =>
      wallet?['currency']?.toString() ??
      CountryRegistration.currencyForCountry(
        wallet?['countryCode']?.toString() ?? 'CO',
      );

  ChildWalletState copyWith({
    ChildWalletStatus? status,
    Map<String, dynamic>? wallet,
    List<ChildWalletCardView>? cards,
    List<Map<String, dynamic>>? history,
    String? childName,
    String? paymentHint,
    bool clearHint = false,
    String? errorMessage,
    bool clearError = false,
    bool? creatingCard,
    String? highlightCardId,
    bool clearHighlight = false,
    String? actionMessage,
    bool clearAction = false,
    int? effectId,
  }) {
    return ChildWalletState(
      status: status ?? this.status,
      wallet: wallet ?? this.wallet,
      cards: cards ?? this.cards,
      history: history ?? this.history,
      childName: childName ?? this.childName,
      paymentHint: clearHint ? null : paymentHint ?? this.paymentHint,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      creatingCard: creatingCard ?? this.creatingCard,
      highlightCardId: clearHighlight
          ? null
          : highlightCardId ?? this.highlightCardId,
      actionMessage: clearAction ? null : actionMessage ?? this.actionMessage,
      effectId: effectId ?? this.effectId,
    );
  }
}

class ChildWalletBloc extends Bloc<ChildWalletEvent, ChildWalletState> {
  ChildWalletBloc(this._repository, {required this.childId})
    : super(const ChildWalletState()) {
    on<ChildWalletStarted>(_onStarted, transformer: restartable());
    on<ChildWalletRecharge>(_onRecharge, transformer: droppable());
    on<ChildWalletCreateCard>(_onCreateCard, transformer: droppable());
  }

  final KidsRepository _repository;
  final String childId;

  Future<void> run(ChildWalletEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onStarted(
    ChildWalletStarted event,
    Emitter<ChildWalletState> emit,
  ) async {
    try {
      await _load(emit);
    } finally {
      _finish(event);
    }
  }

  Future<void> _onRecharge(
    ChildWalletRecharge event,
    Emitter<ChildWalletState> emit,
  ) async {
    try {
      final result = await _repository.rechargeChildWallet(
        childId: childId,
        cardId: event.cardId,
        amount: event.amount,
        currency: event.currency,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          emit(
            state.copyWith(
              actionMessage:
                  'Recarga de ${event.currency} ${event.amount.toStringAsFixed(0)} enviada.',
              effectId: state.effectId + 1,
            ),
          );
          if (isClosed || emit.isDone) return;
          await _load(emit);
        case Failure(:final error):
          emit(
            state.copyWith(
              actionMessage: UserErrorMessage.from(error),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _onCreateCard(
    ChildWalletCreateCard event,
    Emitter<ChildWalletState> emit,
  ) async {
    try {
      emit(state.copyWith(creatingCard: true, clearAction: true));
      final result = await _repository.createChildWalletCard(
        childId: childId,
        displayName: event.displayName,
        currency: event.currency,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          final created = ChildWalletCardView.fromMap(value);
          final highlight = created.id.isNotEmpty ? created.id : null;
          final message = created.id.isNotEmpty
              ? 'Tarjeta "${event.displayName}" creada (ID #${created.id}).'
              : 'Tarjeta "${event.displayName}" creada.';
          emit(
            state.copyWith(
              creatingCard: false,
              highlightCardId: highlight,
              clearHighlight: highlight == null,
              actionMessage: message,
              effectId: state.effectId + 1,
            ),
          );
          if (isClosed || emit.isDone) return;
          await _load(emit, highlightCardId: highlight);
        case Failure(:final error):
          emit(
            state.copyWith(
              creatingCard: false,
              actionMessage: UserErrorMessage.from(error),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _load(
    Emitter<ChildWalletState> emit, {
    String? highlightCardId,
  }) async {
    final highlight = highlightCardId ?? state.highlightCardId;
    final previousName = state.childName;
    final effectId = state.effectId;
    emit(
      state.copyWith(
        status: ChildWalletStatus.loading,
        creatingCard: false,
        clearError: true,
      ),
    );
    final wallet = await _repository.childWallet(childId);
    if (isClosed || emit.isDone) return;
    final cards = await _repository.childWalletCards(childId);
    if (isClosed || emit.isDone) return;
    final history = await _repository.childWalletHistory(childId);
    if (isClosed || emit.isDone) return;
    final paymentMethods = await _repository.childPaymentMethods(childId);
    if (isClosed || emit.isDone) return;
    final profile = await _repository.child(childId);
    if (isClosed || emit.isDone) return;

    String? error;
    Map<String, dynamic>? walletData;
    wallet.when(
      failure: (e) => error = UserErrorMessage.from(e),
      success: (value) => walletData = value,
    );
    var parsedCards = <ChildWalletCardView>[];
    cards.when(
      success: (items) => parsedCards = ChildWalletCardView.listFrom(items),
      failure: (e) => error ??= UserErrorMessage.from(e),
    );
    if (parsedCards.isEmpty && walletData != null) {
      parsedCards = ChildWalletCardView.listFrom(walletData);
    }
    final historyItems = <Map<String, dynamic>>[];
    history.when(
      success: (items) {
        historyItems.addAll(
          items.whereType<Map>().map((item) => Map<String, dynamic>.from(item)),
        );
      },
      failure: (e) => error ??= UserErrorMessage.from(e),
    );
    var childName = previousName;
    profile.when(
      success: (child) {
        final name = child.fullName.trim();
        if (name.isNotEmpty) childName = name;
      },
      failure: (_) {},
    );
    String? paymentHint;
    paymentMethods.when(
      success: (data) {
        final hint = data['hint'] ?? data['setupHint'] ?? data['message'];
        if (hint != null && '$hint'.trim().isNotEmpty) {
          paymentHint = '$hint';
        }
      },
      failure: (_) {},
    );

    emit(
      ChildWalletState(
        status: error != null && walletData == null
            ? ChildWalletStatus.failure
            : ChildWalletStatus.ready,
        wallet: walletData,
        cards: parsedCards,
        history: historyItems,
        childName: childName,
        paymentHint: paymentHint,
        errorMessage: error,
        highlightCardId: highlight,
        effectId: effectId,
      ),
    );
  }

  void _finish(ChildWalletEvent event) {
    if (!event.completer.isCompleted) event.completer.complete(null);
  }
}
