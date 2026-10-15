import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../domain/entities/nfc_models.dart';
import '../../domain/entities/wallet_card.dart';
import '../../domain/repositories/wallet_repository.dart';

sealed class NfcPaySetupEvent {
  const NfcPaySetupEvent();
}

final class NfcPaySetupLoad extends NfcPaySetupEvent {
  const NfcPaySetupLoad({this.initialWalletCardId});

  final String? initialWalletCardId;
}

final class NfcPaySetupSelectCard extends NfcPaySetupEvent {
  const NfcPaySetupSelectCard(this.cardId);

  final String? cardId;
}

final class NfcPaySetupCreate extends NfcPaySetupEvent {
  const NfcPaySetupCreate({
    required this.walletCardId,
    required this.businessId,
    required this.amount,
    required this.currency,
    required this.description,
  });

  final String walletCardId;
  final int businessId;
  final double amount;
  final String currency;
  final String description;
}

enum NfcPaySetupStatus { loading, ready, submitting }

class NfcPaySetupState {
  const NfcPaySetupState({
    this.status = NfcPaySetupStatus.loading,
    this.cards = const [],
    this.selectedCard,
    this.currency = 'COP',
    this.session,
    this.actionError,
    this.signal = 0,
  });

  final NfcPaySetupStatus status;
  final List<WalletCard> cards;
  final WalletCard? selectedCard;
  final String currency;
  final NfcSession? session;
  final Object? actionError;
  final int signal;

  bool get isLoading => status == NfcPaySetupStatus.loading;
  bool get isSubmitting => status == NfcPaySetupStatus.submitting;

  NfcPaySetupState copyWith({
    NfcPaySetupStatus? status,
    List<WalletCard>? cards,
    WalletCard? selectedCard,
    String? currency,
    NfcSession? session,
    Object? actionError,
    int? signal,
    bool clearSession = false,
    bool clearActionError = false,
    bool clearSelectedCard = false,
  }) {
    return NfcPaySetupState(
      status: status ?? this.status,
      cards: cards ?? this.cards,
      selectedCard: clearSelectedCard
          ? null
          : selectedCard ?? this.selectedCard,
      currency: currency ?? this.currency,
      session: clearSession ? null : session ?? this.session,
      actionError: clearActionError ? null : actionError ?? this.actionError,
      signal: signal ?? this.signal,
    );
  }
}

class NfcPaySetupBloc extends Bloc<NfcPaySetupEvent, NfcPaySetupState> {
  NfcPaySetupBloc(this._repository) : super(const NfcPaySetupState()) {
    on<NfcPaySetupLoad>(_onLoad);
    on<NfcPaySetupSelectCard>(_onSelectCard);
    on<NfcPaySetupCreate>(_onCreate, transformer: droppable());
  }

  final WalletRepository _repository;

  Future<void> _onLoad(
    NfcPaySetupLoad event,
    Emitter<NfcPaySetupState> emit,
  ) async {
    final country = CountryRegistration.defaultCountryCode();
    final fallbackCurrency = CountryRegistration.currencyForCountry(country);
    final cardsResult = await _repository.cards();
    if (isClosed || emit.isDone) return;
    cardsResult.when(
      success: (items) {
        WalletCard? selected;
        if (event.initialWalletCardId != null) {
          selected = items
              .where((card) => card.id == event.initialWalletCardId)
              .firstOrNull;
        }
        selected ??=
            items.where((card) => card.isPrimary).firstOrNull ??
            items.firstOrNull;
        final currency = selected?.currency.trim().isNotEmpty == true
            ? selected!.currency.toUpperCase()
            : fallbackCurrency;
        emit(
          state.copyWith(
            status: NfcPaySetupStatus.ready,
            cards: items,
            selectedCard: selected,
            currency: currency,
            clearSession: true,
            clearActionError: true,
          ),
        );
      },
      failure: (_) => emit(
        state.copyWith(
          status: NfcPaySetupStatus.ready,
          currency: fallbackCurrency,
          clearSession: true,
        ),
      ),
    );
  }

  void _onSelectCard(
    NfcPaySetupSelectCard event,
    Emitter<NfcPaySetupState> emit,
  ) {
    final selected = state.cards
        .where((card) => card.id == event.cardId)
        .firstOrNull;
    if (selected == null) {
      emit(state.copyWith(clearSelectedCard: true));
      return;
    }
    final currency = selected.currency.trim().isNotEmpty
        ? selected.currency.toUpperCase()
        : state.currency;
    emit(state.copyWith(selectedCard: selected, currency: currency));
  }

  Future<void> _onCreate(
    NfcPaySetupCreate event,
    Emitter<NfcPaySetupState> emit,
  ) async {
    emit(
      state.copyWith(
        status: NfcPaySetupStatus.submitting,
        clearSession: true,
        clearActionError: true,
      ),
    );
    final result = await _repository.createNfcSession(
      walletCardId: event.walletCardId,
      businessId: event.businessId,
      amount: event.amount,
      currency: event.currency,
      description: event.description,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (session) => emit(
        state.copyWith(
          status: NfcPaySetupStatus.ready,
          session: session,
          signal: state.signal + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: NfcPaySetupStatus.ready,
          actionError: error,
          signal: state.signal + 1,
        ),
      ),
    );
  }
}
