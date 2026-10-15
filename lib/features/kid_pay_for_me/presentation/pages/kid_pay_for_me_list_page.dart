import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../core/utils/pay_for_me_labels.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import 'kid_pay_for_me_request_page.dart';
import 'kid_payment_request_waiting_page.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../bloc/kid_pay_for_me_list_bloc.dart';

class KidPayForMeListPage extends StatelessWidget {
  const KidPayForMeListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidPayForMeListBloc(getIt<KidsRepository>())
        ..add(const KidPayForMeListStarted()),
      child: const _KidPayForMeListView(),
    );
  }
}

class _KidPayForMeListView extends StatelessWidget {
  const _KidPayForMeListView();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<KidPayForMeListBloc>().state;
    final loading =
        state.status == KidPayForMeListStatus.initial ||
        state.status == KidPayForMeListStatus.loading;
    final error = state.errorMessage;
    final items = state.items;
    return Scaffold(
      appBar: AppBar(title: const Text('Historial')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const KidPayForMeRequestPage()),
          );
          if (context.mounted) {
            context.read<KidPayForMeListBloc>().add(const KidPayForMeListStarted());
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('Nueva solicitud'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => context.read<KidPayForMeListBloc>().add(
          const KidPayForMeListStarted(),
        ),
        child: loading
            ? ListView(
                padding: pagePaddingOf(context),
                children: const [CiervoLoadingState(itemCount: 4)],
              )
            : error != null
            ? ListView(
                padding: pagePaddingOf(context),
                children: [
                  Text(error, textAlign: TextAlign.center),
                  TextButton(
                    onPressed: () => context.read<KidPayForMeListBloc>().add(
                      const KidPayForMeListStarted(),
                    ),
                    child: const Text('Reintentar'),
                  ),
                ],
              )
            : items.isEmpty
            ? ListView(
                padding: pagePaddingOf(context),
                children: const [
                  CiervoEmptyState(
                    title: 'Sin historial',
                    description:
                        'Aquí verás fecha, comercio, monto y estado de cada solicitud.',
                    icon: Icons.receipt_long_outlined,
                  ),
                ],
              )
            : ListView.separated(
                padding: pagePaddingOf(context),
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final status = item.statusLabel.isNotEmpty
                      ? item.statusLabel
                      : item.status?.name ?? '${item.statusCode}';
                  final color = PayForMeLabels.statusColor(context, status);
                  return InkWell(
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => KidPaymentRequestWaitingPage(
                            requestId: item.id,
                          ),
                        ),
                      );
                      if (context.mounted) {
                        context.read<KidPayForMeListBloc>().add(
                          const KidPayForMeListStarted(),
                        );
                      }
                    },
                    child: CiervoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.merchantName?.trim().isNotEmpty == true
                                    ? item.merchantName!
                                    : (item.description ?? 'Solicitud'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: color),
                              ),
                              child: Text(
                                PayForMeLabels.statusLabel(status),
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          DisplayFormatters.formatMoney(
                            item.amount,
                            currency: item.currency,
                          ),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (item.approverName?.trim().isNotEmpty == true)
                          Text(
                            'Tutor: ${item.approverName}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (DisplayFormatters.formatBackendDate(
                          item.createdAt,
                        ).isNotEmpty)
                          Text(
                            DisplayFormatters.formatBackendDate(item.createdAt),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (item.isPendingParent)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => context
                                  .read<KidPayForMeListBloc>()
                                  .add(KidPayForMeListCancel(item.id)),
                              icon: const Icon(Icons.cancel_outlined),
                              label: const Text('Cancelar'),
                            ),
                          ),
                      ],
                    ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
