import '../../domain/account_statement.dart';

sealed class FinancialHistoryEvent {
  const FinancialHistoryEvent();
}

final class FinancialHistoryLoad extends FinancialHistoryEvent {
  const FinancialHistoryLoad({this.range});

  final AccountStatementRange? range;
}
