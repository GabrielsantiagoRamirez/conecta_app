import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/payments_repository.dart';
import '../bloc/payments_history_bloc.dart';

class PaymentsHistoryPage extends StatelessWidget {
  const PaymentsHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          PaymentsHistoryBloc(getIt<PaymentsRepository>())
            ..add(const PaymentsHistoryLoad()),
      child: const _PaymentsHistoryView(),
    );
  }
}

class _PaymentsHistoryView extends StatelessWidget {
  const _PaymentsHistoryView();

  Future<void> _load(BuildContext context) {
    final bloc = context.read<PaymentsHistoryBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status == PaymentsHistoryStatus.ready ||
          state.status == PaymentsHistoryStatus.failure,
    );
    bloc.add(const PaymentsHistoryLoad());
    return done;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PaymentsHistoryBloc, PaymentsHistoryState>(
      builder: (context, state) {
        final loading =
            state.status == PaymentsHistoryStatus.initial ||
            state.status == PaymentsHistoryStatus.loading;
        final items = state.items;
        return Scaffold(
          appBar: AppBar(title: const Text('Historial de pagos')),
          body: RefreshIndicator(
            onRefresh: () => _load(context),
            child: loading
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: const [CiervoLoadingState(itemCount: 4)],
                  )
                : state.status == PaymentsHistoryStatus.failure
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      CiervoErrorState(
                        title: 'No pudimos cargar pagos',
                        description: state.errorMessage ?? '',
                        onRetry: () => _load(context),
                      ),
                    ],
                  )
                : items.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: const [
                      CiervoEmptyState(
                        title: 'Sin pagos registrados',
                        description:
                            'Tus pagos con Mercado Pago apareceran aqui.',
                        icon: Icons.payments_outlined,
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return CiervoCard(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${item.type} · ${item.statusLabel}'),
                          subtitle: Text(item.createdAt ?? ''),
                          trailing: Text(
                            '${item.currency} ${item.amount.toStringAsFixed(0)}',
                          ),
                          onTap: item.receiptUrl == null
                              ? null
                              : () => launchUrl(
                                  Uri.parse(item.receiptUrl!),
                                  mode: LaunchMode.externalApplication,
                                ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}
