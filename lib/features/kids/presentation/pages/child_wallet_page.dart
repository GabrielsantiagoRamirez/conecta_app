import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/kids_repository.dart';
import '../bloc/child_wallet_bloc.dart';
import '../utils/child_wallet_card_view.dart';
import 'child_business_payment_page.dart';
import 'child_payment_methods_page.dart';

class ChildWalletPage extends StatelessWidget {
  const ChildWalletPage({required this.childId, super.key});

  final String childId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ChildWalletBloc(getIt<KidsRepository>(), childId: childId)
            ..add(ChildWalletStarted()),
      child: _ChildWalletView(childId: childId),
    );
  }
}

class _ChildWalletView extends StatelessWidget {
  const _ChildWalletView({required this.childId});

  final String childId;

  Future<void> _recharge(BuildContext context, ChildWalletCardView card) async {
    if (card.id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pudimos identificar la tarjeta.')),
      );
      return;
    }
    final currency = card.currency.isNotEmpty
        ? card.currency
        : context.read<ChildWalletBloc>().state.currency;
    final controller = TextEditingController();
    final amount = await showDialog<double?>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Recargar ${card.displayName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tarjeta #${card.id}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Monto ($currency)'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Se debitará de tu tarjeta principal como tutor.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              double.tryParse(controller.text.replaceAll(',', '.')),
            ),
            child: const Text('Recargar'),
          ),
        ],
      ),
    );
    if (amount == null || amount <= 0 || !context.mounted) return;
    context.read<ChildWalletBloc>().add(
      ChildWalletRecharge(cardId: card.id, amount: amount, currency: currency),
    );
  }

  Future<void> _createCard(BuildContext context, ChildWalletState state) async {
    final nameController = TextEditingController(
      text: 'Tarjeta Kids ${state.cards.length + 1}',
    );
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nueva tarjeta Kids'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'Nombre de la tarjeta',
            helperText: 'Usa un nombre distinto para identificarla fácilmente.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    if (created != true || !context.mounted) return;
    final displayName = nameController.text.trim();
    if (displayName.isEmpty) return;
    context.read<ChildWalletBloc>().add(
      ChildWalletCreateCard(displayName: displayName, currency: state.currency),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChildWalletBloc, ChildWalletState>(
      listenWhen: (previous, current) => previous.effectId != current.effectId,
      listener: (context, state) {
        final message = state.actionMessage;
        if (message == null || message.isEmpty) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      },
      builder: (context, state) {
        final currency = state.currency;
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final accent = isDark ? AppColors.primary : theme.colorScheme.primary;
        final loading =
            state.status == ChildWalletStatus.initial ||
            state.status == ChildWalletStatus.loading;
        return Scaffold(
          appBar: AppBar(title: Text('Wallet de ${state.childName}')),
          body: RefreshIndicator(
            onRefresh: () =>
                context.read<ChildWalletBloc>().run(ChildWalletStarted()),
            child: loading
                ? ListView(
                    padding: pagePaddingOf(context),
                    children: const [CiervoLoadingState(itemCount: 4)],
                  )
                : state.errorMessage != null && state.wallet == null
                ? ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      CiervoErrorState(
                        title: 'No pudimos cargar la wallet',
                        description: state.errorMessage!,
                        onRetry: () => context.read<ChildWalletBloc>().add(
                          ChildWalletStarted(),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: maxContentWidthOf(context),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CiervoCard(
                                showGradientOverlay: isDark,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Saldo disponible',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    Text(
                                      '$currency ${_num(state.wallet?['availableBalance'] ?? state.wallet?['balance']).toStringAsFixed(0)}',
                                      style: theme.textTheme.displaySmall
                                          ?.copyWith(
                                            color: accent,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    if (_num(state.wallet?['heldBalance']) > 0)
                                      Text(
                                        'Retenido: $currency ${_num(state.wallet?['heldBalance']).toStringAsFixed(0)}',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                              if (state.paymentHint != null) ...[
                                const SizedBox(height: AppSpacing.md),
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primaryContainer
                                        .withValues(
                                          alpha: isDark ? 0.2 : 0.45,
                                        ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.lightbulb_outline,
                                        color: accent,
                                        size: 20,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          state.paymentHint!,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: AppSpacing.lg),
                              CiervoCard(
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.point_of_sale_outlined,
                                    color: accent,
                                  ),
                                  title: const Text(
                                    'Pagar en comercio permitido',
                                  ),
                                  subtitle: const Text(
                                    'Usa la wallet Kids en un comercio autorizado.',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ChildBusinessPaymentPage(
                                        childId: childId,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              CiervoCard(
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.credit_card_outlined,
                                    color: accent,
                                  ),
                                  title: const Text('Medios de pago'),
                                  subtitle: const Text(
                                    'Tarjetas virtuales Kids y respaldo del tutor.',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ChildPaymentMethodsPage(
                                        childId: childId,
                                        childName: state.childName,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Tarjetas',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: state.creatingCard
                                        ? null
                                        : () => _createCard(context, state),
                                    icon: state.creatingCard
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.add_card_outlined),
                                    label: Text(
                                      state.creatingCard
                                          ? 'Creando...'
                                          : 'Nueva tarjeta',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (state.cards.isEmpty)
                                const CiervoEmptyState(
                                  title: 'Sin tarjetas',
                                  description:
                                      'Este menor aún no tiene tarjetas wallet.',
                                  icon: Icons.credit_card_outlined,
                                )
                              else
                                ...state.cards.map(
                                  (card) => Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: AppSpacing.sm,
                                    ),
                                    child: CiervoCard(
                                      showGradientOverlay:
                                          state.highlightCardId == card.id &&
                                          isDark,
                                      child: ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: CircleAvatar(
                                          backgroundColor: accent.withValues(
                                            alpha: isDark ? 0.22 : 0.14,
                                          ),
                                          child: Text(
                                            card.displayName.isNotEmpty
                                                ? card.displayName
                                                      .substring(0, 1)
                                                      .toUpperCase()
                                                : '#',
                                            style: TextStyle(color: accent),
                                          ),
                                        ),
                                        title: Text(card.displayName),
                                        subtitle: Text(
                                          '${card.subtitle}\nDisponible: ${card.currency} ${card.balance.toStringAsFixed(0)}',
                                        ),
                                        isThreeLine: true,
                                        trailing: IconButton(
                                          tooltip: 'Recargar tarjeta',
                                          icon: const Icon(
                                            Icons
                                                .account_balance_wallet_outlined,
                                          ),
                                          onPressed: card.isBlocked
                                              ? null
                                              : () => _recharge(context, card),
                                        ),
                                        tileColor:
                                            state.highlightCardId == card.id
                                            ? theme
                                                  .colorScheme
                                                  .primaryContainer
                                                  .withValues(
                                                    alpha: isDark ? 0.28 : 0.35,
                                                  )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                'Historial',
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (state.history.isEmpty)
                                const CiervoEmptyState(
                                  title: 'Sin movimientos',
                                  description:
                                      'Aún no hay transacciones registradas.',
                                  icon: Icons.receipt_long_outlined,
                                )
                              else
                                ...state.history.map(
                                  (item) => Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: AppSpacing.sm,
                                    ),
                                    child: CiervoCard(
                                      child: ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(
                                          '${item['description'] ?? item['type'] ?? 'Movimiento'}',
                                        ),
                                        subtitle: Text(
                                          '${item['createdAt'] ?? ''}',
                                        ),
                                        trailing: Text(
                                          '$currency ${_num(item['amount']).toStringAsFixed(0)}',
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

double _num(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
