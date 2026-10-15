import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../family_payments/presentation/pages/family_payment_methods_page.dart';
import '../../domain/repositories/kids_repository.dart';
import '../bloc/child_payment_methods_bloc.dart';

/// Configuración de medios de pago del menor según contrato §6.6 y §10.
class ChildPaymentMethodsPage extends StatelessWidget {
  const ChildPaymentMethodsPage({
    required this.childId,
    required this.childName,
    super.key,
  });

  final String childId;
  final String childName;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ChildPaymentMethodsBloc(
        getIt<KidsRepository>(),
        childId: childId,
      )..add(ChildPaymentMethodsStarted()),
      child: _ChildPaymentMethodsView(childName: childName),
    );
  }
}

class _ChildPaymentMethodsView extends StatefulWidget {
  const _ChildPaymentMethodsView({required this.childName});

  final String childName;

  @override
  State<_ChildPaymentMethodsView> createState() =>
      _ChildPaymentMethodsViewState();
}

class _ChildPaymentMethodsViewState extends State<_ChildPaymentMethodsView> {
  bool _usePrimaryTouched = false;
  bool _usePrimary = true;
  bool _cardTouched = false;
  String? _selectedCardId;

  Future<void> _save(bool usePrimary, String? selectedCardId) async {
    context.read<ChildPaymentMethodsBloc>().add(
      ChildPaymentMethodsSave(
        usePrimaryCard: usePrimary,
        cardId: selectedCardId,
      ),
    );
  }

  void _reload() {
    context.read<ChildPaymentMethodsBloc>().add(ChildPaymentMethodsStarted());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? AppColors.primary : theme.colorScheme.primary;

    return BlocConsumer<ChildPaymentMethodsBloc, ChildPaymentMethodsState>(
      listenWhen: (previous, current) => previous.effectId != current.effectId,
      listener: (context, state) {
        final message = state.actionMessage;
        if (message == null || message.isEmpty) return;
        if (message == 'Tarjeta del tutor vinculada.') {
          setState(() {
            _usePrimaryTouched = false;
            _cardTouched = false;
          });
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      },
      builder: (context, state) {
        final loading =
            state.status == ChildPaymentMethodsStatus.initial ||
            state.status == ChildPaymentMethodsStatus.loading;
        final usePrimary = _usePrimaryTouched ? _usePrimary : state.usePrimary;
        final selectedCardId = _cardTouched
            ? _selectedCardId
            : state.linkedCardId;
        final hint = state.hint;
        return Scaffold(
          appBar: AppBar(title: const Text('Medios de pago Kids')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 4),
                )
              : state.status == ChildPaymentMethodsStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar la configuración',
                    description: state.errorMessage ?? 'Inténtalo de nuevo.',
                    onRetry: _reload,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => context.read<ChildPaymentMethodsBloc>().run(
                    ChildPaymentMethodsStarted(),
                  ),
                  child: ListView(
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
                                      'Pagos de ${widget.childName}',
                                      style: theme.textTheme.titleLarge,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      'Las tarjetas Kids son virtuales (saldo prepago). '
                                      'Visa/Mastercard del tutor se tokenizan por separado '
                                      'y se usan como respaldo.',
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              if (hint != null) ...[
                                const SizedBox(height: AppSpacing.md),
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primaryContainer
                                        .withValues(alpha: isDark ? 0.2 : 0.45),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.info_outline, color: accent),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          hint,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                'Tarjetas Kids (virtuales)',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (state.virtualCards.isEmpty)
                                const CiervoCard(
                                  child: Text(
                                    'Aún no hay tarjetas virtuales. Créalas desde la wallet del menor.',
                                  ),
                                )
                              else
                                ...state.virtualCards.map(
                                  (card) => Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: AppSpacing.sm,
                                    ),
                                    child: CiervoCard(
                                      child: ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: CircleAvatar(
                                          backgroundColor: accent.withValues(
                                            alpha: isDark ? 0.2 : 0.12,
                                          ),
                                          child: Icon(
                                            Icons.credit_card,
                                            color: accent,
                                          ),
                                        ),
                                        title: Text(card.displayName),
                                        subtitle: Text(
                                          'Saldo: ${card.currency} ${card.balance.toStringAsFixed(0)}',
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                'Respaldo del tutor (Visa/Mastercard)',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (state.backupCards.isEmpty) ...[
                                CiervoCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const Text(
                                        'Las tarjetas del tutor se registran en Cuentas de respaldo Kids.',
                                      ),
                                    ],
                                  ),
                                ),
                              ] else ...[
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Usar tarjeta principal'),
                                  value: usePrimary,
                                  onChanged: (value) => setState(() {
                                    _usePrimaryTouched = true;
                                    _usePrimary = value;
                                  }),
                                ),
                                if (!usePrimary)
                                  CiervoCard(
                                    child: Column(
                                      children: state.backupCards
                                          .map(
                                            (card) => RadioListTile<String>(
                                              value: card.id,
                                              groupValue: selectedCardId,
                                              onChanged: (value) => setState(() {
                                                _cardTouched = true;
                                                _selectedCardId = value;
                                              }),
                                              title: Text(
                                                card.alias.isNotEmpty
                                                    ? card.alias
                                                    : card.maskedNumber,
                                              ),
                                              subtitle: Text(
                                                '${card.brand} · ${card.maskedNumber}',
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                                const SizedBox(height: AppSpacing.sm),
                                CiervoButton(
                                  label: state.saving
                                      ? 'Guardando...'
                                      : 'Vincular al menor',
                                  icon: Icons.link,
                                  state: state.saving
                                      ? CiervoButtonState.loading
                                      : CiervoButtonState.normal,
                                  onPressed: state.saving
                                      ? null
                                      : () => _save(usePrimary, selectedCardId),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                TextButton.icon(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const FamilyPaymentMethodsPage(),
                                    ),
                                  ),
                                  icon: const Icon(Icons.settings_outlined),
                                  label: const Text(
                                    'Gestionar tarjetas del tutor',
                                  ),
                                ),
                              ],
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
