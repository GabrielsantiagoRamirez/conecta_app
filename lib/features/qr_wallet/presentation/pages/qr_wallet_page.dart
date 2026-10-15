// ignore_for_file: unnecessary_underscores

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../data/qr_wallet_repository.dart';
import '../../domain/entities/ciervo_qr_item.dart';
import '../bloc/qr_wallet_bloc.dart';
import '../widgets/ciervo_qr_card.dart';

class QrWalletPage extends StatelessWidget {
  const QrWalletPage({this.initialTabIndex = 0, super.key});

  final int initialTabIndex;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          QrWalletBloc(getIt<QrWalletRepository>())..add(QrWalletLoadRequested()),
      child: _QrWalletView(initialTabIndex: initialTabIndex),
    );
  }
}

class _QrWalletView extends StatefulWidget {
  const _QrWalletView({required this.initialTabIndex});

  final int initialTabIndex;

  @override
  State<_QrWalletView> createState() => _QrWalletViewState();
}

class _QrWalletViewState extends State<_QrWalletView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<QrWalletBloc, QrWalletState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        if (state.effect == QrWalletEffect.failed && state.errorMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
        if (state.effect == QrWalletEffect.redeemed) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Beneficio redimido.')));
          context.read<QrWalletBloc>().add(QrWalletLoadRequested());
        }
        final detail = state.detail;
        if (state.effect == QrWalletEffect.detail && detail != null) {
          _showQrDetail(detail);
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Mis QR'),
            bottom: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(text: 'Activos'),
                Tab(text: 'Entradas'),
                Tab(text: 'Regalo'),
                Tab(text: 'Beneficios'),
              ],
            ),
          ),
          body: state.status == QrWalletStatus.initial ||
                  state.status == QrWalletStatus.loading && state.bookings.isEmpty
              ? const CiervoLoadingState(itemCount: 4)
              : state.status == QrWalletStatus.failure
              ? CiervoErrorState(
                  title: 'No pudimos cargar tus QR',
                  description: state.errorMessage ?? 'Intenta de nuevo.',
                  onRetry: () => context.read<QrWalletBloc>().add(
                    QrWalletLoadRequested(),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => context.read<QrWalletBloc>().run(
                    QrWalletLoadRequested(),
                  ),
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _QrList(
                        items: state.activeItems,
                        errors: state.errors,
                        emptyTitle: 'Sin QR activos',
                        emptyDescription:
                            'Tus reservas, entradas, tarjetas regalo y beneficios activos apareceran aqui.',
                        onRefreshItem: _refreshItem,
                        onRedeemItem: _redeemItem,
                      ),
                      _QrList(
                        items: state.tickets,
                        errors: state.errors,
                        emptyTitle: 'Sin entradas',
                        emptyDescription:
                            'Tus entradas de eventos apareceran aqui cuando existan.',
                        onRefreshItem: _refreshItem,
                        onRedeemItem: _redeemItem,
                      ),
                      _QrList(
                        items: state.giftCards,
                        errors: state.errors,
                        emptyTitle: 'Sin tarjetas regalo',
                        emptyDescription:
                            'Tus tarjetas regalo y su historial apareceran aqui.',
                        onRefreshItem: _refreshItem,
                        onRedeemItem: _redeemItem,
                      ),
                      _QrList(
                        items: state.benefits,
                        errors: state.errors,
                        header: _PointsHeader(points: state.points),
                        emptyTitle: 'Sin beneficios',
                        emptyDescription:
                            'Tu catalogo, puntos e historial de redenciones apareceran aqui.',
                        onRefreshItem: _refreshItem,
                        onRedeemItem: _redeemItem,
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  void _refreshItem(CiervoQrItem item) {
    context.read<QrWalletBloc>().add(QrWalletRefreshItemRequested(item));
  }

  void _redeemItem(CiervoQrItem item) {
    context.read<QrWalletBloc>().add(QrWalletRedeemRequested(item));
  }

  void _showQrDetail(CiervoQrItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: CiervoQrCard(
            item: item,
            onRefresh: () {
              Navigator.pop(sheetContext);
              _refreshItem(item);
            },
          ),
        ),
      ),
    );
  }
}
class _QrList extends StatelessWidget {
  const _QrList({
    required this.items,
    required this.errors,
    required this.emptyTitle,
    required this.emptyDescription,
    required this.onRefreshItem,
    required this.onRedeemItem,
    this.header,
  });

  final List<CiervoQrItem> items;
  final List<String> errors;
  final String emptyTitle;
  final String emptyDescription;
  final ValueChanged<CiervoQrItem> onRefreshItem;
  final ValueChanged<CiervoQrItem> onRedeemItem;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          if (header != null) ...[
            header!,
            const SizedBox(height: AppSpacing.md),
          ],
          if (errors.isNotEmpty) _Warnings(errors: errors),
          CiervoEmptyState(
            title: emptyTitle,
            description: emptyDescription,
            icon: Icons.qr_code_2_outlined,
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount:
          items.length + (errors.isEmpty ? 0 : 1) + (header == null ? 0 : 1),
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        if (header != null && index == 0) return header!;
        if (errors.isNotEmpty && index == 0) {
          return _Warnings(errors: errors);
        }
        final offset = (errors.isEmpty ? 0 : 1) + (header == null ? 0 : 1);
        if (errors.isNotEmpty && header != null && index == 1) {
          return _Warnings(errors: errors);
        }
        final item = items[index - offset];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CiervoQrCard(
              item: item,
              onRefresh: () => onRefreshItem(item),
              onTap: () => onRefreshItem(item),
            ),
            if (item.canRedeemFromCatalog) ...[
              const SizedBox(height: AppSpacing.xs),
              FilledButton.icon(
                onPressed: () => onRedeemItem(item),
                icon: const Icon(Icons.redeem_outlined),
                label: const Text('Redimir beneficio'),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _PointsHeader extends StatelessWidget {
  const _PointsHeader({required this.points});

  final int? points;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          const Icon(Icons.stars_outlined),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              points == null ? 'Puntos no disponibles' : 'Mis puntos: $points',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Warnings extends StatelessWidget {
  const _Warnings({required this.errors});

  final List<String> errors;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Notas de integracion',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          ...errors.map((error) => Text('- $error')),
        ],
      ),
    ),
  );
}
