import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../loyalty/data/loyalty_repository.dart';
import '../../../memberships/presentation/bloc/membership_bloc.dart';
import '../../../qr_wallet/presentation/pages/qr_wallet_page.dart';
import '../../data/cashback_repository.dart';
import '../bloc/cashback_bloc.dart';

class CashbackPage extends StatelessWidget {
  const CashbackPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CashbackBloc(
        getIt<CashbackRepository>(),
        getIt<LoyaltyRepository>(),
      )..add(const CashbackStarted()),
      child: const _CashbackView(),
    );
  }
}

class _CashbackView extends StatelessWidget {
  const _CashbackView();

  Future<void> _redeem(BuildContext context, int maxPoints) async {
    final controller = TextEditingController();
    final noteController = TextEditingController();
    final points = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Canjear puntos'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Disponibles: $maxPoints puntos'),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Puntos a canjear',
                hintText: 'Ej. 500',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(labelText: 'Nota (opcional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value <= 0) return;
              if (value > maxPoints) return;
              Navigator.pop(context, value);
            },
            child: const Text('Canjear'),
          ),
        ],
      ),
    );
    final noteText = noteController.text.trim();
    controller.dispose();
    noteController.dispose();
    if (points == null || !context.mounted) return;

    context.read<CashbackBloc>().add(
      CashbackRedeem(points: points, note: noteText.isEmpty ? null : noteText),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CashbackBloc, CashbackState>(
      listenWhen: (previous, current) => previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final loading =
            state.status == CashbackStatus.initial ||
            state.status == CashbackStatus.loading;
        if (loading && state.summary == null && state.balance == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Cashback y puntos')),
            body: const CiervoLoadingState(itemCount: 4),
          );
        }
        final redeemable =
            state.summary?.pointsAvailable ?? state.balance?.balance ?? 0;
        return Scaffold(
          appBar: AppBar(title: const Text('Cashback y puntos')),
          body: RefreshIndicator(
            onRefresh: () async => context.read<CashbackBloc>().add(
              const CashbackStarted(),
            ),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                _LoyaltySummaryCard(summary: state.summary),
                const SizedBox(height: AppSpacing.md),
                _PointsBalanceCard(balance: state.balance),
                const SizedBox(height: AppSpacing.md),
                if (redeemable > 0) ...[
                  CiervoButton(
                    label: 'Canjear puntos',
                    icon: Icons.redeem_outlined,
                    state: state.redeeming
                        ? CiervoButtonState.loading
                        : CiervoButtonState.normal,
                    onPressed: state.redeeming
                        ? null
                        : () => _redeem(context, redeemable),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                const _PlanBenefitSummary(),
                const SizedBox(height: AppSpacing.md),
                _HistoryList(history: state.history),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const QrWalletPage(),
                    ),
                  ),
                  icon: const Icon(Icons.card_giftcard_outlined),
                  label: const Text('Ver beneficios disponibles'),
                ),
                if (state.errors.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  CiervoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: state.errors.map(Text.new).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LoyaltySummaryCard extends StatelessWidget {
  const _LoyaltySummaryCard({required this.summary});

  final LoyaltySummary? summary;

  @override
  Widget build(BuildContext context) {
    if (summary == null) {
      return const CiervoEmptyState(
        title: 'Resumen no disponible',
        description: 'No pudimos cargar tu nivel de lealtad.',
        icon: Icons.stars_outlined,
      );
    }
    return CiervoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tu nivel', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(
            summary!.level,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Cashback',
                  value: '${summary!.cashbackAvailable}',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MetricTile(
                  label: 'Puntos',
                  value: '${summary!.pointsAvailable}',
                ),
              ),
            ],
          ),
          if (summary!.progressPercent > 0) ...[
            const SizedBox(height: AppSpacing.md),
            LinearProgressIndicator(
              value: (summary!.progressPercent / 100).clamp(0.0, 1.0),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Progreso al siguiente nivel: ${summary!.progressPercent}%',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _PointsBalanceCard extends StatelessWidget {
  const _PointsBalanceCard({required this.balance});

  final PointsBalance? balance;

  @override
  Widget build(BuildContext context) {
    if (balance == null) {
      return const SizedBox.shrink();
    }
    return CiervoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Balance de puntos',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${balance!.balance}',
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Ganados',
                  value: '${balance!.earned}',
                ),
              ),
              Expanded(
                child: _MetricTile(
                  label: 'Gastados',
                  value: '${balance!.spent}',
                ),
              ),
              Expanded(
                child: _MetricTile(
                  label: 'Revertidos',
                  value: '${balance!.reversed}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall),
      Text(value, style: Theme.of(context).textTheme.titleMedium),
    ],
  );
}

class _PlanBenefitSummary extends StatelessWidget {
  const _PlanBenefitSummary();

  @override
  Widget build(BuildContext context) {
    final membership = context.watch<MembershipBloc>().state;
    final planName = membership.isLoaded ? membership.planName : 'tu plan';
    final pointsLimit = membership.limits['points.multiplier'];
    final cashbackLimit =
        membership.limits['cashback.multiplier'] ??
        membership.limits['cashbackPercent'];
    final multiplier = pointsLimit?.multiplier ?? cashbackLimit?.multiplier;
    final percentOrFactor =
        pointsLimit?.limitValue ?? cashbackLimit?.limitValue;

    String benefitLine;
    if (multiplier != null && multiplier > 0) {
      benefitLine =
          'Con $planName acumulas puntos con multiplicador ${multiplier}x.';
    } else if (percentOrFactor != null && percentOrFactor > 0) {
      benefitLine =
          'Con $planName tu beneficio de puntos/cashback es ${percentOrFactor}x.';
    } else {
      benefitLine =
          'Ganas puntos y cashback al pagar con CIERVO en comercios participantes. '
          'Tu plan $planName define el beneficio.';
    }

    return CiervoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tu beneficio', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(benefitLine),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Los movimientos aparecen abajo cuando acumules puntos.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.history});

  final List<Map<String, dynamic>> history;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const CiervoEmptyState(
        title: 'Sin historial de puntos',
        description:
            'Cuando uses Ciervo y acumules puntos, tus movimientos aparecerán aquí.',
        icon: Icons.timeline_outlined,
      );
    }
    return CiervoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Historial', style: Theme.of(context).textTheme.titleLarge),
          ...history
              .take(20)
              .map(
                (item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${item['description'] ?? item['type'] ?? 'Movimiento'}',
                  ),
                  subtitle: Text('${item['createdAt'] ?? item['date'] ?? ''}'),
                  trailing: Text('${item['points'] ?? item['amount'] ?? ''}'),
                ),
              ),
        ],
      ),
    );
  }
}

