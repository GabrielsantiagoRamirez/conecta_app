// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/family_payments_repository.dart';
import '../bloc/family_payment_methods_bloc.dart';
import '../bloc/family_payment_methods_state.dart';
import '../../domain/entities/family_payment_card.dart';
import '../widgets/family_payment_card_tile.dart';
import 'add_family_card_page.dart';
import 'mercado_pago_3ds_page.dart';

class FamilyPaymentMethodsPage extends StatelessWidget {
  const FamilyPaymentMethodsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          FamilyPaymentMethodsBloc(getIt<FamilyPaymentsRepository>())
            ..add(FamilyPaymentMethodsLoad()),
      child: const _FamilyPaymentMethodsView(),
    );
  }
}

class _FamilyPaymentMethodsView extends StatelessWidget {
  const _FamilyPaymentMethodsView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<FamilyPaymentMethodsBloc, FamilyPaymentMethodsState>(
      listener: (context, state) {
        final message = state.errorMessage ?? state.successMessage;
        if (message != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Métodos de pago')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final cubit = context.read<FamilyPaymentMethodsBloc>();
              final added = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => AddFamilyCardPage(cubit: cubit),
                ),
              );
              if (!context.mounted) return;
              if (added == true) {
                await cubit.run(FamilyPaymentMethodsLoad());
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Tu tarjeta ya está disponible para pagos familiares.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.add_card),
            label: const Text('Agregar tarjeta'),
          ),
          body: RefreshIndicator(
            onRefresh: () => context.read<FamilyPaymentMethodsBloc>().run(
              FamilyPaymentMethodsLoad(),
            ),
            child: ListView(
              padding: pagePaddingOf(context),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Text(
                  'Tarjetas Visa/Mastercard registradas para respaldar pagos de tus hijos.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
                if (state.status == FamilyPaymentMethodsStatus.loading ||
                    state.status == FamilyPaymentMethodsStatus.initial)
                  const CiervoLoadingState(itemCount: 3)
                else if (state.status == FamilyPaymentMethodsStatus.failure)
                  CiervoErrorState(
                    title: 'No pudimos cargar tus tarjetas',
                    description: state.errorMessage ?? 'Intenta nuevamente.',
                    onRetry: () {
                      context.read<FamilyPaymentMethodsBloc>().add(
                        FamilyPaymentMethodsLoad(),
                      );
                    },
                  )
                else if (state.cards.isEmpty)
                  const CiervoEmptyState(
                    title: 'Sin tarjetas registradas',
                    description:
                        'Aún no tienes tarjetas guardadas. Toca "Agregar tarjeta" para registrar una Visa o Mastercard y respaldar pagos familiares.',
                    icon: Icons.credit_card_off_outlined,
                  )
                else ...[
                  Text(
                    '${state.cards.length} tarjeta${state.cards.length == 1 ? '' : 's'} registrada${state.cards.length == 1 ? '' : 's'}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...state.cards.map(
                    (card) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: CiervoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FamilyPaymentCardTile(
                              card: card,
                              onTap: () => _openActions(context, card),
                            ),
                            const Divider(height: 1),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [
                                if (!card.isPrimary)
                                  OutlinedButton(
                                    onPressed: state.actionCardId == card.id
                                        ? null
                                        : () => context
                                              .read<FamilyPaymentMethodsBloc>()
                                              .add(
                                                FamilyPaymentMethodsSetPrimary(
                                                  card.id,
                                                ),
                                              ),
                                    child: const Text('Principal'),
                                  ),
                                if (!card.isBackup)
                                  OutlinedButton(
                                    onPressed: state.actionCardId == card.id
                                        ? null
                                        : () => context
                                              .read<FamilyPaymentMethodsBloc>()
                                              .add(
                                                FamilyPaymentMethodsSetBackup(
                                                  card.id,
                                                ),
                                              ),
                                    child: const Text('Respaldo'),
                                  ),
                                OutlinedButton(
                                  onPressed: state.actionCardId == card.id
                                      ? null
                                      : () async {
                                          final cubit = context
                                              .read<FamilyPaymentMethodsBloc>();
                                          final updated =
                                              await Navigator.of(
                                                context,
                                              ).push<bool>(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      BlocProvider.value(
                                                        value: cubit,
                                                        child:
                                                            EditFamilyCardAliasPage(
                                                              card: card,
                                                            ),
                                                      ),
                                                ),
                                              );
                                          if (updated == true &&
                                              context.mounted) {
                                            await cubit.run(
                                              FamilyPaymentMethodsLoad(),
                                            );
                                          }
                                        },
                                  child: const Text('Editar alias'),
                                ),
                                OutlinedButton(
                                  onPressed: state.actionCardId == card.id
                                      ? null
                                      : () {
                                          final cubit = context
                                              .read<FamilyPaymentMethodsBloc>();
                                          if (card.isFrozen) {
                                            cubit.add(
                                              FamilyPaymentMethodsUnfreeze(
                                                card.id,
                                              ),
                                            );
                                          } else {
                                            cubit.add(
                                              FamilyPaymentMethodsFreeze(
                                                card.id,
                                              ),
                                            );
                                          }
                                        },
                                  child: Text(
                                    card.isFrozen ? 'Descongelar' : 'Congelar',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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

  Future<void> _openActions(
    BuildContext context,
    FamilyPaymentCard card,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Editar alias'),
              onTap: () => Navigator.pop(context, 'alias'),
            ),
            if (!card.isPrimary)
              ListTile(
                leading: const Icon(Icons.star_outline),
                title: const Text('Marcar como principal'),
                onTap: () => Navigator.pop(context, 'primary'),
              ),
            if (!card.isBackup)
              ListTile(
                leading: const Icon(Icons.backup_outlined),
                title: const Text('Marcar como respaldo'),
                onTap: () => Navigator.pop(context, 'backup'),
              ),
            ListTile(
              leading: Icon(
                card.isFrozen ? Icons.ac_unit : Icons.ac_unit_outlined,
              ),
              title: Text(
                card.isFrozen ? 'Descongelar tarjeta' : 'Congelar tarjeta',
              ),
              onTap: () => Navigator.pop(context, 'freeze'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Eliminar tarjeta'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    final cubit = context.read<FamilyPaymentMethodsBloc>();
    switch (action) {
      case 'alias':
        final updated = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => BlocProvider.value(
              value: cubit,
              child: EditFamilyCardAliasPage(card: card),
            ),
          ),
        );
        if (updated == true) await cubit.run(FamilyPaymentMethodsLoad());
      case 'primary':
        await cubit.run(FamilyPaymentMethodsSetPrimary(card.id));
      case 'backup':
        await cubit.run(FamilyPaymentMethodsSetBackup(card.id));
      case 'freeze':
        if (card.isFrozen) {
          await cubit.run(FamilyPaymentMethodsUnfreeze(card.id));
        } else {
          await cubit.run(FamilyPaymentMethodsFreeze(card.id));
        }
      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Eliminar tarjeta'),
            content: const Text(
              'Esta tarjeta dejará de estar disponible como fuente de pago.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await cubit.run(FamilyPaymentMethodsDeleteCard(card.id));
        }
    }
  }
}
