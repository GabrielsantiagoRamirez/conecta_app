// ignore_for_file: unnecessary_underscores, deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../users/domain/entities/user_search_result.dart';
import '../../../users/presentation/pages/user_search_page.dart';
import '../../domain/models/ticket_models.dart';
import '../../domain/repositories/tickets_repository.dart';
import '../bloc/tickets_wallet_bloc.dart';
import '../bloc/tickets_wallet_state.dart';

class TicketsWalletPage extends StatelessWidget {
  const TicketsWalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          TicketsWalletBloc(getIt<TicketsRepository>())
            ..add(const TicketsWalletLoad()),
      child: const _TicketsWalletView(),
    );
  }
}

class _TicketsWalletView extends StatefulWidget {
  const _TicketsWalletView();

  @override
  State<_TicketsWalletView> createState() => _TicketsWalletViewState();
}

class _TicketsWalletViewState extends State<_TicketsWalletView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _reload() {
    final bloc = context.read<TicketsWalletBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status == TicketsWalletStatus.loaded ||
          state.status == TicketsWalletStatus.empty ||
          state.status == TicketsWalletStatus.failure,
    );
    bloc.add(const TicketsWalletLoad());
    return done;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis entradas'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Activas'),
            Tab(text: 'Historial'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Explorar',
            onPressed: () => context.push('/tickets'),
            icon: const Icon(Icons.explore_outlined),
          ),
        ],
      ),
      body: BlocBuilder<TicketsWalletBloc, TicketsWalletState>(
        builder: (context, state) {
          if (state.status == TicketsWalletStatus.initial ||
              state.status == TicketsWalletStatus.loading) {
            return const CiervoLoadingState(itemCount: 4);
          }
          if (state.status == TicketsWalletStatus.failure) {
            return CiervoErrorState(
              title: 'No pudimos cargar tus entradas',
              description: state.errorMessage ?? 'Intenta nuevamente.',
              onRetry: _reload,
            );
          }
          return TabBarView(
            controller: _tabs,
            children: [
              _TicketList(
                items: state.active,
                emptyTitle: 'Sin entradas activas',
                emptyDescription:
                    'Cuando compres cine, conciertos u otros eventos aparecerán aquí.',
                onRefresh: _reload,
              ),
              _TicketList(
                items: state.history,
                emptyTitle: 'Sin historial',
                emptyDescription:
                    'Tus entradas usadas o canceladas saldrán aquí.',
                onRefresh: _reload,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TicketList extends StatelessWidget {
  const _TicketList({
    required this.items,
    required this.emptyTitle,
    required this.emptyDescription,
    required this.onRefresh,
  });

  final List<WalletTicket> items;
  final String emptyTitle;
  final String emptyDescription;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return CiervoEmptyState(
        title: emptyTitle,
        description: emptyDescription,
        icon: Icons.confirmation_number_outlined,
        actionLabel: 'Explorar eventos',
        onAction: () => context.push('/tickets'),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final ticket = items[index];
          return Card(
            child: ListTile(
              title: Text(ticket.title),
              subtitle: Text(
                [
                  ticket.ticketId,
                  ticket.status,
                  if (ticket.startsAt != null)
                    DisplayFormatters.formatDate(
                      ticket.startsAt!,
                      includeTime: true,
                    ),
                ].join(' · '),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(
                '/tickets/wallet/${Uri.encodeComponent(ticket.ticketId)}',
              ),
            ),
          );
        },
      ),
    );
  }
}

class TicketWalletDetailPage extends StatelessWidget {
  const TicketWalletDetailPage({required this.ticketId, super.key});

  final String ticketId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          TicketsWalletBloc(getIt<TicketsRepository>())
            ..add(TicketsWalletLoadDetail(ticketId)),
      child: _TicketWalletDetailView(ticketId: ticketId),
    );
  }
}

class _TicketWalletDetailView extends StatelessWidget {
  const _TicketWalletDetailView({required this.ticketId});

  final String ticketId;

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String confirm,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirm),
          ),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocListener<TicketsWalletBloc, TicketsWalletState>(
      listenWhen: (previous, current) =>
          current.actionToken != previous.actionToken &&
          current.actionMessage != null,
      listener: (context, state) {
        final message = state.actionMessage;
        if (message == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Detalle de entrada')),
        body: BlocBuilder<TicketsWalletBloc, TicketsWalletState>(
          builder: (context, state) {
            final ticket = state.ticket;
            if ((state.status == TicketsWalletStatus.initial ||
                    state.status == TicketsWalletStatus.loading) &&
                ticket == null) {
              return const CiervoLoadingState(itemCount: 3);
            }
            if (state.status == TicketsWalletStatus.failure || ticket == null) {
              return CiervoErrorState(
                title: 'No pudimos cargar la entrada',
                description: state.errorMessage ?? 'Intenta nuevamente.',
                onRetry: () => context.read<TicketsWalletBloc>().add(
                  TicketsWalletLoadDetail(ticketId),
                ),
              );
            }
            final qr = ticket.qr ?? ticket.ticketId;
            final busy = state.status == TicketsWalletStatus.submitting;
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Text(
                  ticket.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text('${ticket.ticketId} · ${ticket.status}'),
                if (ticket.venue != null) Text(ticket.venue!),
                if (ticket.startsAt != null)
                  Text(
                    DisplayFormatters.formatDate(
                      ticket.startsAt!,
                      includeTime: true,
                    ),
                  ),
                if (ticket.seatIds.isNotEmpty)
                  Text('Asientos: ${ticket.seatIds.join(', ')}'),
                if (ticket.amount != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    DisplayFormatters.formatMoney(
                      ticket.amount!,
                      currency: ticket.currency,
                    ),
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: scheme.primary),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: QrImageView(
                      data: qr.startsWith('CIERVO-TICKET-')
                          ? qr
                          : 'CIERVO-TICKET-$qr',
                      size: 220,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (!busy) ...[
                  CiervoButton(
                    label: 'Regalar entrada',
                    onPressed: () async {
                      final picked = await Navigator.of(context)
                          .push<UserSearchResult>(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const UserSearchPage(pickRecipient: true),
                            ),
                          );
                      if (picked == null || !context.mounted) return;
                      context.read<TicketsWalletBloc>().add(
                        TicketsWalletGift(
                          ticketId: ticket.ticketId,
                          recipientName: picked.fullName,
                          recipientUserId: int.tryParse(picked.userId),
                          recipientCiervoUserCode: picked.ciervoUserCode,
                        ),
                      );
                    },
                  ),
                  if (ticket.giftId != null && ticket.giftId!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    CiervoButton(
                      label: 'Aceptar regalo',
                      onPressed: () => context.read<TicketsWalletBloc>().add(
                        TicketsWalletRespondGift(
                          ticketId: ticket.ticketId,
                          giftId: ticket.giftId!,
                          accept: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoButton(
                      label: 'Rechazar regalo',
                      variant: CiervoButtonVariant.secondary,
                      onPressed: () => context.read<TicketsWalletBloc>().add(
                        TicketsWalletRespondGift(
                          ticketId: ticket.ticketId,
                          giftId: ticket.giftId!,
                          accept: false,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  CiervoButton(
                    label: 'Cancelar entrada',
                    variant: CiervoButtonVariant.secondary,
                    onPressed: () async {
                      final ok = await _confirm(
                        context,
                        title: 'Cancelar entrada',
                        body: '¿Seguro que quieres cancelar esta entrada?',
                        confirm: 'Sí, cancelar',
                      );
                      if (!ok || !context.mounted) return;
                      context.read<TicketsWalletBloc>().add(
                        TicketsWalletCancel(ticket.ticketId),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  CiervoButton(
                    label: 'Solicitar reembolso',
                    variant: CiervoButtonVariant.secondary,
                    onPressed: () async {
                      final ok = await _confirm(
                        context,
                        title: 'Solicitar reembolso',
                        body:
                            '¿Quieres solicitar el reembolso de esta entrada?',
                        confirm: 'Sí, reembolsar',
                      );
                      if (!ok || !context.mounted) return;
                      context.read<TicketsWalletBloc>().add(
                        TicketsWalletRefund(ticket.ticketId),
                      );
                    },
                  ),
                ] else
                  const Center(child: CircularProgressIndicator()),
              ],
            );
          },
        ),
      ),
    );
  }
}
