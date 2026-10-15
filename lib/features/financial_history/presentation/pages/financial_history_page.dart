import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/ciervo_page_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/ciervo_share.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../../wallet/presentation/pages/transfer_page.dart';
import '../../../wallet/presentation/pages/wallet_page.dart';
import '../../domain/account_statement.dart';
import '../../domain/entities/financial_history_item.dart';
import '../../domain/repositories/financial_history_repository.dart';
import '../bloc/financial_history_bloc.dart';
import '../bloc/financial_history_state.dart';
import '../utils/receipt_share_text.dart';
import 'financial_movement_detail_page.dart';

class FinancialHistoryPage extends StatelessWidget {
  const FinancialHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FinancialHistoryBloc(
        getIt<FinancialHistoryRepository>(),
        getIt<WalletRepository>(),
      )..add(const FinancialHistoryLoad()),
      child: const _AccountStatementView(),
    );
  }
}

class _AccountStatementView extends StatelessWidget {
  const _AccountStatementView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Estado de cuenta'),
        actions: [
          IconButton(
            tooltip: 'Compartir',
            onPressed: () {
              final state = context.read<FinancialHistoryBloc>().state;
              CiervoShare.shareText(
                ReceiptShareText.fromStatement(
                  rangeLabel: state.range?.label ?? '',
                  summary: state.summary,
                ),
                subject: 'Estado de cuenta CIERVO',
              );
            },
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: BlocBuilder<FinancialHistoryBloc, FinancialHistoryState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () async {
              final bloc = context.read<FinancialHistoryBloc>();
              final pending = bloc.stream.firstWhere(
                (next) =>
                    next.status == FinancialHistoryStatus.loaded ||
                    next.status == FinancialHistoryStatus.empty ||
                    next.status == FinancialHistoryStatus.failure,
              );
              bloc.add(FinancialHistoryLoad(range: state.range));
              await pending;
            },
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                _PeriodChips(
                  selected:
                      state.range?.period ?? AccountStatementPeriod.thisWeek,
                  onSelected: (period) async {
                    if (period == AccountStatementPeriod.custom) {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2024),
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                      );
                      if (picked == null || !context.mounted) return;
                      context.read<FinancialHistoryBloc>().add(
                        FinancialHistoryLoad(
                          range: AccountStatementRange.of(
                            AccountStatementPeriod.custom,
                            customFrom: picked.start,
                            customTo: picked.end,
                          ),
                        ),
                      );
                      return;
                    }
                    context.read<FinancialHistoryBloc>().add(
                      FinancialHistoryLoad(
                        range: AccountStatementRange.of(period),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                if (state.range != null)
                  Text(
                    'Período: ${state.range!.label}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                const SizedBox(height: AppSpacing.md),
                _NetHeader(state: state),
                const SizedBox(height: AppSpacing.md),
                _WhereIsMyMoney(state: state),
                const SizedBox(height: AppSpacing.md),
                if (state.status == FinancialHistoryStatus.loading)
                  const CiervoLoadingState()
                else if (state.status == FinancialHistoryStatus.failure)
                  CiervoErrorState(
                    title: 'No pudimos cargar el estado de cuenta',
                    description: state.errorMessage ?? 'Intenta nuevamente.',
                    onRetry: () => context.read<FinancialHistoryBloc>().add(
                      FinancialHistoryLoad(range: state.range),
                    ),
                  )
                else ...[
                  _BreakdownCard(state: state),
                  const SizedBox(height: AppSpacing.md),
                  _DailyChart(state: state),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Movimientos',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (state.items.isEmpty)
                    const CiervoEmptyState(
                      title: 'Sin movimientos en este período',
                      description:
                          'Cuando recargues, pagues o transfieras, verás el detalle aquí.',
                      icon: Icons.timeline_outlined,
                    )
                  else
                    ...state.items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(
                          bottom: CiervoPageLayout.cardGap,
                        ),
                        child: _MovementRow(item: item),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  CiervoButton(
                    label: 'Compartir estado de cuenta',
                    icon: Icons.share_outlined,
                    onPressed: () => CiervoShare.shareText(
                      ReceiptShareText.fromStatement(
                        rangeLabel: state.range?.label ?? '',
                        summary: state.summary,
                      ),
                      subject: 'Estado de cuenta CIERVO',
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PeriodChips extends StatelessWidget {
  const _PeriodChips({required this.selected, required this.onSelected});

  final AccountStatementPeriod selected;
  final ValueChanged<AccountStatementPeriod> onSelected;

  @override
  Widget build(BuildContext context) {
    const options = <AccountStatementPeriod, String>{
      AccountStatementPeriod.today: 'Hoy',
      AccountStatementPeriod.thisWeek: 'Esta semana',
      AccountStatementPeriod.lastWeek: 'Semana anterior',
      AccountStatementPeriod.thisMonth: 'Este mes',
      AccountStatementPeriod.custom: 'Personalizado',
    };
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: options.entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: FilterChip(
              label: Text(entry.value),
              selected: selected == entry.key,
              onSelected: (_) => onSelected(entry.key),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _NetHeader extends StatelessWidget {
  const _NetHeader({required this.state});
  final FinancialHistoryState state;

  @override
  Widget build(BuildContext context) {
    final summary = state.summary;
    return CiervoCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Movimiento neto',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            DisplayFormatters.formatMoney(
              summary.net,
              currency: summary.currency,
            ),
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Ingresos ${DisplayFormatters.formatMoney(summary.credits, currency: summary.currency)} · '
            'Salidas ${DisplayFormatters.formatMoney(summary.debits, currency: summary.currency)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _WhereIsMyMoney extends StatelessWidget {
  const _WhereIsMyMoney({required this.state});
  final FinancialHistoryState state;

  @override
  Widget build(BuildContext context) {
    final s = state.summary;
    return CiervoCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '¿Dónde está mi dinero?',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          _kv(
            context,
            'Disponible en wallet',
            DisplayFormatters.formatMoney(s.available, currency: s.currency),
            bold: true,
          ),
          _kv(
            context,
            'Retenido',
            DisplayFormatters.formatMoney(s.held, currency: s.currency),
          ),
          _kv(
            context,
            'Saldo total',
            DisplayFormatters.formatMoney(s.totalBalance, currency: s.currency),
          ),
          _kv(
            context,
            'Neto del período',
            DisplayFormatters.formatMoney(s.net, currency: s.currency),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: CiervoButton(
                  label: 'Recargar',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const WalletPage()),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: CiervoButton(
                  label: 'Enviar',
                  variant: CiervoButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TransferPage(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kv(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({required this.state});
  final FinancialHistoryState state;

  @override
  Widget build(BuildContext context) {
    final buckets = state.summary.buckets;
    if (buckets.isEmpty) return const SizedBox.shrink();
    return CiervoCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Detalle', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final bucket in buckets)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(bucket.label),
              subtitle: Text(
                '${bucket.count} movimiento${bucket.count == 1 ? '' : 's'}',
              ),
              trailing: Text(
                DisplayFormatters.formatMoney(
                  bucket.amount,
                  currency: state.currency,
                ),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              onTap: () => _showBucket(context, bucket),
            ),
        ],
      ),
    );
  }

  void _showBucket(BuildContext context, AccountStatementBucket bucket) {
    final items = state.items
        .where((item) => AccountStatement.bucketKey(item) == bucket.key)
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(bucket.label)),
          body: ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) => _MovementRow(item: items[index]),
          ),
        ),
      ),
    );
  }
}

class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.state});
  final FinancialHistoryState state;

  @override
  Widget build(BuildContext context) {
    final range = state.range;
    if (range == null) return const SizedBox.shrink();
    final days = <DateTime>[];
    var cursor = DateTime(range.from.year, range.from.month, range.from.day);
    final last = DateTime(range.to.year, range.to.month, range.to.day);
    while (!cursor.isAfter(last) && days.length < 31) {
      days.add(cursor);
      cursor = cursor.add(const Duration(days: 1));
    }
    if (days.isEmpty) return const SizedBox.shrink();
    final values = [for (final day in days) state.summary.dailyNet[day] ?? 0.0];
    final maxAbs = values.fold<double>(
      1,
      (prev, value) => value.abs() > prev ? value.abs() : prev,
    );

    return CiervoCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Movimiento por día',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < days.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: GestureDetector(
                        onTap: () => _showDay(context, days[i], values[i]),
                        child: FractionallySizedBox(
                          heightFactor: (values[i].abs() / maxAbs).clamp(
                            0.04,
                            1,
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: values[i] >= 0
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context).colorScheme.error,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Text(
                '${days.first.day}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const Spacer(),
              Text(
                '${days.last.day}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Toca un día para ver sus movimientos',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  void _showDay(BuildContext context, DateTime day, double net) {
    final items = state.items.where((item) {
      final date = item.date?.toLocal();
      if (date == null) return false;
      return date.year == day.year &&
          date.month == day.month &&
          date.day == day.day;
    }).toList();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: Text(
              '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}',
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(
                'Neto ${DisplayFormatters.formatMoney(net, currency: state.currency)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              if (items.isEmpty)
                const CiervoEmptyState(
                  title: 'Sin movimientos este día',
                  description: 'Elige otro día del gráfico.',
                  icon: Icons.event_busy_outlined,
                )
              else
                ...items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _MovementRow(item: item),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.item});
  final FinancialHistoryItem item;

  @override
  Widget build(BuildContext context) {
    final signedAmount = item.isCredit ? item.amount : -item.amount;
    return InkWell(
      onTap: () => openFinancialMovementDetail(context, item),
      borderRadius: BorderRadius.circular(16),
      child: CiervoCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(
              item.isCredit
                  ? Icons.south_west_rounded
                  : Icons.north_east_rounded,
              color: item.isCredit
                  ? Colors.green.shade400
                  : Colors.red.shade300,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.displayTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    AccountStatement.bucketLabel(
                      AccountStatement.bucketKey(item),
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Text(
              DisplayFormatters.formatMoney(
                signedAmount,
                currency: item.currency,
              ),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: item.isCredit
                    ? Colors.green.shade400
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
