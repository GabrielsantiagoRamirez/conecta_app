import '../../../receipts/domain/entities/receipt.dart';
import '../../domain/account_statement.dart';
import '../../domain/entities/financial_history_item.dart';

abstract final class ReceiptShareText {
  static String fromReceipt(Receipt receipt) {
    final buffer = StringBuffer()
      ..writeln('Comprobante CIERVO')
      ..writeln(receipt.title)
      ..writeln(
        'Valor: ${receipt.currency} ${receipt.amount.toStringAsFixed(0)}',
      )
      ..writeln('Estado: ${receipt.status}');
    if (receipt.description != null && receipt.description!.isNotEmpty) {
      buffer.writeln('Concepto: ${receipt.description}');
    }
    if (receipt.date != null) {
      buffer.writeln('Fecha: ${receipt.date!.toLocal()}');
    }
    buffer.writeln('Referencia: ${receipt.id}');
    if (receipt.publicReceiptUrl != null &&
        receipt.publicReceiptUrl!.isNotEmpty) {
      buffer.writeln(receipt.publicReceiptUrl);
    } else {
      buffer.writeln('¡Gracias por confiar en CIERVO!');
    }
    return buffer.toString().trim();
  }

  static String fromMovement(FinancialHistoryItem item) {
    final buffer = StringBuffer()
      ..writeln('Movimiento CIERVO')
      ..writeln(item.displayTitle)
      ..writeln(
        '${item.isCredit ? 'Ingreso' : 'Egreso'}: ${item.currency} ${item.amount.toStringAsFixed(0)}',
      )
      ..writeln('Estado: ${item.status}');
    if (item.date != null) {
      buffer.writeln('Fecha: ${item.date!.toLocal()}');
    }
    if (item.balanceAfter != null) {
      buffer.writeln(
        'Saldo: ${item.currency} ${item.balanceAfter!.toStringAsFixed(0)}',
      );
    }
    buffer.writeln('Referencia: ${item.sourceId}');
    buffer.writeln('¡Gracias por confiar en CIERVO!');
    return buffer.toString().trim();
  }

  static String fromStatement({
    required String rangeLabel,
    required AccountStatementSummary summary,
  }) {
    final buffer = StringBuffer()
      ..writeln('CIERVO — Estado de cuenta')
      ..writeln('Período: $rangeLabel')
      ..writeln()
      ..writeln(
        'Movimiento neto: ${summary.currency} ${summary.net.toStringAsFixed(0)}',
      )
      ..writeln(
        'Ingresos: ${summary.currency} ${summary.credits.toStringAsFixed(0)}',
      )
      ..writeln(
        'Salidas: ${summary.currency} ${summary.debits.toStringAsFixed(0)}',
      )
      ..writeln()
      ..writeln('¿Dónde está mi dinero?')
      ..writeln(
        'Disponible: ${summary.currency} ${summary.available.toStringAsFixed(0)}',
      )
      ..writeln(
        'Retenido: ${summary.currency} ${summary.held.toStringAsFixed(0)}',
      )
      ..writeln(
        'Saldo total: ${summary.currency} ${summary.totalBalance.toStringAsFixed(0)}',
      );
    if (summary.buckets.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('Detalle');
      for (final bucket in summary.buckets) {
        buffer.writeln(
          '${bucket.label}: ${summary.currency} ${bucket.amount.toStringAsFixed(0)} (${bucket.count})',
        );
      }
    }
    buffer.writeln();
    buffer.writeln('¡Gracias por confiar en CIERVO!');
    return buffer.toString().trim();
  }
}
