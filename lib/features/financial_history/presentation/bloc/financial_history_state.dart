import '../../domain/account_statement.dart';
import '../../domain/entities/financial_history_item.dart';

enum FinancialHistoryStatus { initial, loading, loaded, empty, failure }

class FinancialHistoryState {
  const FinancialHistoryState({
    this.status = FinancialHistoryStatus.initial,
    this.items = const [],
    this.errorMessage,
    this.range,
    this.available = 0,
    this.held = 0,
    this.totalBalance = 0,
    this.currency = 'COP',
  });

  final FinancialHistoryStatus status;
  final List<FinancialHistoryItem> items;
  final String? errorMessage;
  final AccountStatementRange? range;
  final double available;
  final double held;
  final double totalBalance;
  final String currency;

  AccountStatementSummary get summary => AccountStatement.fromItems(
    items: items,
    currency: currency,
    available: available,
    held: held,
    totalBalance: totalBalance,
  );
}
