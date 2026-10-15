import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../domain/account_statement.dart';
import '../../domain/repositories/financial_history_repository.dart';
import 'financial_history_event.dart';
import 'financial_history_state.dart';

export 'financial_history_event.dart';

class FinancialHistoryBloc
    extends Bloc<FinancialHistoryEvent, FinancialHistoryState> {
  FinancialHistoryBloc(this._repository, this._walletRepository)
    : super(const FinancialHistoryState()) {
    on<FinancialHistoryLoad>(_onLoad, transformer: restartable());
  }

  final FinancialHistoryRepository _repository;
  final WalletRepository _walletRepository;

  Future<void> _onLoad(
    FinancialHistoryLoad event,
    Emitter<FinancialHistoryState> emit,
  ) async {
    final resolved =
        event.range ??
        AccountStatementRange.of(AccountStatementPeriod.thisWeek);
    emit(
      FinancialHistoryState(
        status: FinancialHistoryStatus.loading,
        range: resolved,
        available: state.available,
        held: state.held,
        totalBalance: state.totalBalance,
        currency: state.currency,
      ),
    );

    var available = 0.0;
    var held = 0.0;
    var total = 0.0;
    var currency = state.currency;
    final cardsResult = await _walletRepository.cards();
    if (isClosed || emit.isDone) return;
    cardsResult.when(
      success: (cards) {
        final card =
            cards.where((item) => item.isPrimary).firstOrNull ??
            (cards.isEmpty ? null : cards.first);
        if (card != null) {
          available = card.availableBalance;
          held = card.heldBalance;
          total = card.balance;
          currency = card.currency;
        }
      },
      failure: (_) {},
    );

    final result = await _repository.history(
      from: resolved.from,
      to: resolved.to,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) {
        final clubItems = items.where(AccountStatement.isClubMovement).toList();
        emit(
          FinancialHistoryState(
            status: clubItems.isEmpty
                ? FinancialHistoryStatus.empty
                : FinancialHistoryStatus.loaded,
            items: clubItems,
            range: resolved,
            available: available,
            held: held,
            totalBalance: total,
            currency: currency,
          ),
        );
      },
      failure: (error) => emit(
        FinancialHistoryState(
          status: FinancialHistoryStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          range: resolved,
          available: available,
          held: held,
          totalBalance: total,
          currency: currency,
        ),
      ),
    );
  }
}
