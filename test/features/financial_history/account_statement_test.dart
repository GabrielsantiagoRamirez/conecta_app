import 'package:ciervo_clud/features/financial_history/domain/account_statement.dart';
import 'package:ciervo_clud/features/financial_history/domain/entities/financial_history_item.dart';
import 'package:flutter_test/flutter_test.dart';

FinancialHistoryItem _item({
  required String type,
  required String direction,
  required double amount,
  String source = 'wallet_transaction',
  String? referenceType,
  DateTime? date,
}) {
  return FinancialHistoryItem(
    id: '$source:1',
    source: source,
    sourceId: 1,
    type: type,
    direction: direction,
    amount: amount,
    currency: 'COP',
    status: 'Succeeded',
    date: date ?? DateTime(2026, 8, 31, 12),
    description: type,
    referenceType: referenceType,
  );
}

void main() {
  group('AccountStatementRange', () {
    test('thisWeek starts Monday and ends Sunday', () {
      final range = AccountStatementRange.of(
        AccountStatementPeriod.thisWeek,
        now: DateTime(2026, 9, 2, 15),
      );
      expect(range.from, DateTime(2026, 8, 31));
      expect(range.to.weekday, DateTime.sunday);
      expect(range.from.weekday, DateTime.monday);
    });

    test('lastWeek is the previous Monday-Sunday', () {
      final range = AccountStatementRange.of(
        AccountStatementPeriod.lastWeek,
        now: DateTime(2026, 9, 2),
      );
      expect(range.from, DateTime(2026, 8, 24));
      expect(range.to.isBefore(DateTime(2026, 8, 31)), isTrue);
    });
  });

  group('AccountStatement buckets', () {
    test('ignores ride and tourism-like movements', () {
      final summary = AccountStatement.fromItems(
        items: [
          _item(type: 'Payment', direction: 'Credit', amount: 1000),
          _item(
            type: 'TripFare',
            direction: 'Credit',
            amount: 50000,
            source: 'ubitt',
          ),
          _item(
            type: 'TourismBooking',
            direction: 'Debit',
            amount: 80000,
            referenceType: 'tourism',
          ),
        ],
      );
      expect(summary.credits, 1000);
      expect(summary.debits, 0);
    });

    test('groups recharge, commission and NFC', () {
      final summary = AccountStatement.fromItems(
        items: [
          _item(type: 'Recharge', direction: 'Credit', amount: 20000),
          _item(type: 'Commission', direction: 'Debit', amount: 200),
          _item(
            type: 'Payment',
            direction: 'Debit',
            amount: 5000,
            referenceType: 'nfc',
          ),
        ],
      );
      expect(summary.credits, 20000);
      expect(summary.debits, 5200);
      expect(summary.net, 14800);
      expect(
        summary.buckets.map((b) => b.key),
        containsAll(['recharge', 'commission', 'nfc']),
      );
    });

    test('payment requests do not use the old in-substring credit rule', () {
      final item = _item(
        type: 'PayForMe',
        direction: 'RequestedFromMe',
        amount: 15000,
        source: 'payment_request',
      );
      expect(item.isCredit, isFalse);
      expect(AccountStatement.bucketKey(item), 'request');
    });
  });
}
