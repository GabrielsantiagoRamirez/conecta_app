import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../data/transport_repository.dart';
import '../bloc/transport_bloc.dart';

class TransportPage extends StatelessWidget {
  const TransportPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TransportBloc(getIt<TransportRepository>())
        ..add(const TransportStarted()),
      child: const _TransportView(),
    );
  }
}

class _TransportView extends StatelessWidget {
  const _TransportView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TransportBloc, TransportState>(
      listenWhen: (previous, current) => previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final validation = state.validation;
        if (validation != null) {
          showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              icon: const Icon(Icons.verified_outlined),
              title: const Text('Validación exitosa'),
              content: Text(
                '${validation['msg'] ?? validation['message'] ?? 'Tu tarjeta fue validada correctamente.'}',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          );
          return;
        }
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final loading =
            state.status == TransportStatus.initial ||
            state.status == TransportStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Transporte')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: state.creating
                ? null
                : () => context.read<TransportBloc>().add(
                    const TransportCreateCard(),
                  ),
            icon: state.creating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_card_outlined),
            label: Text(state.creating ? 'Creando…' : 'Nueva tarjeta'),
          ),
          body: loading && state.cards.isEmpty
              ? const CiervoLoadingState()
              : RefreshIndicator(
                  onRefresh: () async => context.read<TransportBloc>().add(
                    const TransportStarted(),
                  ),
                  child: _TransportBody(state: state),
                ),
        );
      },
    );
  }
}

class _TransportBody extends StatelessWidget {
  const _TransportBody({required this.state});

  final TransportState state;

  @override
  Widget build(BuildContext context) {
    final moduleStatus = state.cards
        .map((card) => card.moduleStatus)
        .whereType<String>()
        .firstOrNull;
    final isPilot = moduleStatus?.toLowerCase() == 'pilot';
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
              if (isPilot)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: CiervoCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.science_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            DisplayLabels.moduleStatusLabel(moduleStatus),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              CiervoCard(
                child: Row(
                  children: [
                    Icon(
                      Icons.directions_bus_filled,
                      color: Theme.of(context).colorScheme.primary,
                      size: 32,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        'Administra tus tarjetas de transporte y consulta descuentos disponibles en tu ciudad.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Mis tarjetas',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (state.cards.isEmpty)
                const CiervoEmptyState(
                  title: 'Sin tarjetas',
                  description:
                      'Crea una tarjeta para validar tu acceso al transporte y ver descuentos.',
                  icon: Icons.credit_card,
                )
              else
                ...state.cards.map(
                  (card) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _CardTile(
                      card: card,
                      onValidate: () => context.read<TransportBloc>().add(
                        TransportValidate(card.id),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              Text('Descuentos', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              if (state.discounts.isEmpty)
                const CiervoEmptyState(
                  title: 'Sin descuentos',
                  description:
                      'Aún no hay descuentos de transporte configurados en tu zona.',
                  icon: Icons.local_offer_outlined,
                )
              else
                ...state.discounts.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: CiervoCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.percent,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: Text(
                          '${item['name'] ?? item['title'] ?? 'Descuento'}',
                        ),
                        subtitle: Text(
                          DisplayLabels.sanitizeDiscountDescription(
                            '${item['description'] ?? ''}',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({required this.card, required this.onValidate});

  final TransportCard card;
  final VoidCallback onValidate;

  @override
  Widget build(BuildContext context) {
    final status = DisplayLabels.transportCardStatus(card.status);
    final statusColor = card.status.toLowerCase() == 'active'
        ? Colors.green
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return CiervoCard(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.directions_bus_outlined),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.publicCode ?? card.cardNumber ?? 'Tarjeta ${card.id}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (card.balance != null)
                  Text(
                    'Saldo: ${card.balance} ${card.currency ?? ''}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          FilledButton.tonal(
            onPressed: onValidate,
            child: const Text('Validar'),
          ),
        ],
      ),
    );
  }
}

