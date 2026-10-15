import 'entities/financial_history_item.dart';

enum AccountStatementPeriod { today, thisWeek, lastWeek, thisMonth, custom }

class AccountStatementRange {
  const AccountStatementRange({
    required this.period,
    required this.from,
    required this.to,
  });

  final AccountStatementPeriod period;
  final DateTime from;
  final DateTime to;

  static AccountStatementRange of(
    AccountStatementPeriod period, {
    DateTime? now,
    DateTime? customFrom,
    DateTime? customTo,
  }) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    switch (period) {
      case AccountStatementPeriod.today:
        return AccountStatementRange(
          period: period,
          from: today,
          to: today
              .add(const Duration(days: 1))
              .subtract(const Duration(milliseconds: 1)),
        );
      case AccountStatementPeriod.thisWeek:
        final start = today.subtract(Duration(days: today.weekday - 1));
        return AccountStatementRange(
          period: period,
          from: start,
          to: start
              .add(const Duration(days: 7))
              .subtract(const Duration(milliseconds: 1)),
        );
      case AccountStatementPeriod.lastWeek:
        final thisStart = today.subtract(Duration(days: today.weekday - 1));
        final start = thisStart.subtract(const Duration(days: 7));
        return AccountStatementRange(
          period: period,
          from: start,
          to: thisStart.subtract(const Duration(milliseconds: 1)),
        );
      case AccountStatementPeriod.thisMonth:
        final start = DateTime(today.year, today.month, 1);
        final next = DateTime(today.year, today.month + 1, 1);
        return AccountStatementRange(
          period: period,
          from: start,
          to: next.subtract(const Duration(milliseconds: 1)),
        );
      case AccountStatementPeriod.custom:
        final start = customFrom ?? today;
        final end = customTo ?? today;
        final from = DateTime(start.year, start.month, start.day);
        final toDay = DateTime(end.year, end.month, end.day);
        return AccountStatementRange(
          period: period,
          from: from,
          to: toDay
              .add(const Duration(days: 1))
              .subtract(const Duration(milliseconds: 1)),
        );
    }
  }

  String get label {
    String d(DateTime value) =>
        '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
    return '${d(from)} → ${d(to)}';
  }
}

class AccountStatementBucket {
  const AccountStatementBucket({
    required this.key,
    required this.label,
    required this.amount,
    required this.count,
  });

  final String key;
  final String label;
  final double amount;
  final int count;
}

class AccountStatementSummary {
  const AccountStatementSummary({
    required this.currency,
    required this.credits,
    required this.debits,
    required this.buckets,
    required this.dailyNet,
    this.available = 0,
    this.held = 0,
    this.totalBalance = 0,
  });

  final String currency;
  final double credits;
  final double debits;
  final List<AccountStatementBucket> buckets;
  final Map<DateTime, double> dailyNet;
  final double available;
  final double held;
  final double totalBalance;

  double get net => credits - debits;
}

abstract final class AccountStatement {
  static const ignoredKeys = {
    'move',
    'trip',
    'ride',
    'ubitt',
    'tourism',
    'tourist',
    'didi',
  };

  static bool isClubMovement(FinancialHistoryItem item) {
    final haystack =
        '${item.type} ${item.referenceType ?? ''} ${item.source}'.toLowerCase();
    return !ignoredKeys.any(haystack.contains);
  }

  static String bucketKey(FinancialHistoryItem item) {
    final t = item.type.toLowerCase();
    final r = (item.referenceType ?? '').toLowerCase();
    if (t.contains('recharge') || r.contains('recharge')) return 'recharge';
    if (t.contains('refund')) return 'refund';
    if (t.contains('commission')) return 'commission';
    if (t.contains('adjust')) return 'adjustment';
    if (t.contains('nfc') || r.contains('nfc')) return 'nfc';
    if (t.contains('transfer') || r.contains('transfer') || r.contains('p2p')) {
      return 'transfer';
    }
    if (t.contains('membership') || r.contains('membership')) {
      return 'membership';
    }
    if (t.contains('delivery') ||
        r.contains('delivery') ||
        r.contains('order')) {
      return 'delivery';
    }
    if (t.contains('bonus') || r.contains('bonus') || r.contains('reward')) {
      return 'bonus';
    }
    if (item.source.contains('payment_request') ||
        t.contains('payment_request') ||
        r.contains('paymentrequest')) {
      return 'request';
    }
    if (t.contains('cashback') || r.contains('cashback')) return 'bonus';
    if (t.contains('payment')) return item.isCredit ? 'in' : 'out';
    if (item.isCredit) return 'in';
    return 'out';
  }

  static String bucketLabel(String key) => switch (key) {
    'recharge' => 'Recargas',
    'refund' => 'Reembolsos',
    'commission' => 'Comisión Ciervo',
    'adjustment' => 'Ajustes',
    'nfc' => 'Pagos NFC / tap',
    'transfer' => 'Transferencias',
    'membership' => 'Membresías',
    'delivery' => 'Pedidos',
    'bonus' => 'Bonos y recompensas',
    'request' => 'Solicitudes de pago',
    'in' => 'Otros ingresos',
    'out' => 'Otros pagos',
    _ => key,
  };

  static AccountStatementSummary fromItems({
    required List<FinancialHistoryItem> items,
    String currency = 'COP',
    double available = 0,
    double held = 0,
    double totalBalance = 0,
  }) {
    var credits = 0.0;
    var debits = 0.0;
    final totals = <String, double>{};
    final counts = <String, int>{};
    final daily = <DateTime, double>{};

    for (final item in items) {
      if (!isClubMovement(item)) continue;
      final amount = item.amount;
      final key = bucketKey(item);
      final signed = item.isCredit ? amount : -amount;
      totals[key] = (totals[key] ?? 0) + signed;
      counts[key] = (counts[key] ?? 0) + 1;
      if (item.isCredit) {
        credits += amount;
      } else {
        debits += amount;
      }
      final date = item.date?.toLocal();
      if (date != null) {
        final day = DateTime(date.year, date.month, date.day);
        daily[day] = (daily[day] ?? 0) + signed;
      }
    }

    const order = [
      'recharge',
      'in',
      'transfer',
      'nfc',
      'delivery',
      'membership',
      'bonus',
      'request',
      'refund',
      'out',
      'commission',
      'adjustment',
    ];
    final buckets = [
      for (final key in order)
        if ((totals[key] ?? 0) != 0)
          AccountStatementBucket(
            key: key,
            label: bucketLabel(key),
            amount: totals[key]!,
            count: counts[key] ?? 0,
          ),
    ];

    return AccountStatementSummary(
      currency: currency,
      credits: credits,
      debits: debits,
      buckets: buckets,
      dailyNet: daily,
      available: available,
      held: held,
      totalBalance: totalBalance,
    );
  }
}
