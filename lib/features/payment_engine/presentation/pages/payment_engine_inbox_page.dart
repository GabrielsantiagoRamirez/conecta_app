import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../data/payment_engine_repository.dart';
import '../../domain/payment_engine_models.dart';
import '../bloc/payment_engine_bloc.dart';
import 'payment_engine_confirm_page.dart';
import 'payment_engine_share_page.dart';

class PaymentEngineInboxPage extends StatelessWidget {
  const PaymentEngineInboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          PaymentEngineBloc(getIt<PaymentEngineRepository>())
            ..add(PaymentEngineInboxRequested()),
      child: const _PaymentEngineInboxView(),
    );
  }
}

class _PaymentEngineInboxView extends StatefulWidget {
  const _PaymentEngineInboxView();

  @override
  State<_PaymentEngineInboxView> createState() =>
      _PaymentEngineInboxViewState();
}

class _PaymentEngineInboxViewState extends State<_PaymentEngineInboxView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PaymentEngineBloc, PaymentEngineState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Solicitudes de pago'),
            bottom: TabBar(
              controller: _tabs,
              tabs: const [
                Tab(text: 'Pagar'),
                Tab(text: 'Autorizar'),
                Tab(text: 'Enviadas'),
              ],
            ),
          ),
          body: state.status == PaymentEngineStatus.initial ||
                  state.status == PaymentEngineStatus.loading
              ? const CiervoLoadingState()
              : state.errorMessage != null
              ? Center(child: Text(state.errorMessage!))
              : TabBarView(
                  controller: _tabs,
                  children: [
                    _RequestList(
                      items: state.inbox,
                      empty: 'Nadie te pidió un pago.',
                      onOpen: _openConfirm,
                    ),
                    _RequestList(
                      items: state.authorizations,
                      empty: 'No hay autorizaciones pendientes.',
                      onOpen: _openConfirm,
                    ),
                    _RequestList(
                      items: state.sent,
                      empty: 'Aún no has creado cobros.',
                      onOpen: _openSent,
                    ),
                  ],
                ),
        );
      },
    );
  }

  Future<void> _openConfirm(PaymentEngineRequest item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaymentEngineConfirmPage(request: item),
      ),
    );
    if (!mounted) return;
    await context.read<PaymentEngineBloc>().run(PaymentEngineInboxRequested());
  }

  Future<void> _openSent(PaymentEngineRequest item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaymentEngineSharePage(request: item),
      ),
    );
    if (!mounted) return;
    await context.read<PaymentEngineBloc>().run(PaymentEngineInboxRequested());
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({
    required this.items,
    required this.empty,
    required this.onOpen,
  });

  final List<PaymentEngineRequest> items;
  final String empty;
  final ValueChanged<PaymentEngineRequest> onOpen;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return CiervoEmptyState(
        title: 'Nada por aquí',
        description: empty,
        icon: Icons.inbox_outlined,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final item = items[index];
        return CiervoCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.counterpartyName),
            subtitle: Text(
              '${item.concept ?? 'Pago'} · ${item.statusLabel}',
            ),
            trailing: Text(
              DisplayFormatters.formatMoney(
                item.displayAmount,
                currency: item.currency,
              ),
            ),
            onTap: () => onOpen(item),
          ),
        );
      },
    );
  }
}
