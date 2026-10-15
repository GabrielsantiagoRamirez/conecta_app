import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../bloc/marketplace_orders_bloc.dart';

class MarketplaceOrdersPage extends StatelessWidget {
  const MarketplaceOrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          MarketplaceOrdersBloc(getIt<MarketplaceRepository>())
            ..add(const MarketplaceOrdersLoad()),
      child: const _MarketplaceOrdersView(),
    );
  }
}

class _MarketplaceOrdersView extends StatelessWidget {
  const _MarketplaceOrdersView();

  @override
  Widget build(BuildContext context) {
    return BlocListener<MarketplaceOrdersBloc, MarketplaceOrdersState>(
      listenWhen: (previous, next) => previous.noticeSeq != next.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Mis pedidos')),
        body: BlocBuilder<MarketplaceOrdersBloc, MarketplaceOrdersState>(
          builder: (context, state) {
            if (state.status == MarketplaceOrdersStatus.loading ||
                state.status == MarketplaceOrdersStatus.initial) {
              return const Center(child: CiervoLoadingState(itemCount: 4));
            }
            if (state.status == MarketplaceOrdersStatus.failure) {
              return CiervoErrorState(
                title: 'No pudimos cargar pedidos',
                description: state.errorMessage ?? 'Intenta de nuevo.',
                onRetry: () => context.read<MarketplaceOrdersBloc>().add(
                  const MarketplaceOrdersLoad(),
                ),
              );
            }
            if (state.orders.isEmpty) {
              return CiervoEmptyState(
                title: 'Sin pedidos',
                description:
                    'Cuando compres en el marketplace aparecerán aquí.',
                icon: Icons.receipt_long_outlined,
                actionLabel: 'Ir al marketplace',
                onAction: () => context.go('/'),
              );
            }
            return RefreshIndicator(
              onRefresh: () async => context.read<MarketplaceOrdersBloc>().add(
                const MarketplaceOrdersLoad(),
              ),
              child: ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: state.orders.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final order = state.orders[index];
                  return Card(
                    color: AppColors.surfaceHigh,
                    child: ListTile(
                      title: Text(order.promotionTitle),
                      subtitle: Text(
                        '${order.businessName}\n'
                        '${order.status} · '
                        '${DisplayFormatters.formatMoney(order.total, currency: order.currency)}',
                        style: AppTextStyles.bodyMuted,
                      ),
                      isThreeLine: true,
                      trailing:
                          order.status == 'pending' ||
                              order.status == 'pending_payment'
                          ? TextButton(
                              onPressed: () => context
                                  .read<MarketplaceOrdersBloc>()
                                  .add(MarketplaceOrdersCancel(order.id)),
                              child: const Text('Cancelar'),
                            )
                          : Text('#${order.id}'),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
