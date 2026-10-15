import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/ciervo_empty_state.dart';
import '../../staff_scanner/domain/entities/staff_scanner_models.dart';
import '../data/staff_orders_repository.dart';
import '../domain/staff_order.dart';
import 'bloc/staff_orders_bloc.dart';
import 'staff_order_detail_page.dart';

class StaffOrdersPage extends StatelessWidget {
  const StaffOrdersPage({required this.permissions, super.key});

  final StaffPermissions permissions;

  @override
  Widget build(BuildContext context) {
    final businessId = permissions.businessId!;
    return BlocProvider(
      create: (_) => StaffOrdersBloc(getIt<StaffOrdersRepository>())
        ..add(StaffOrdersStarted(businessId: businessId)),
      child: _StaffOrdersView(permissions: permissions),
    );
  }
}

class _StaffOrdersView extends StatelessWidget {
  const _StaffOrdersView({required this.permissions});

  final StaffPermissions permissions;

  static const _statuses = [
    'pending',
    'accepted',
    'preparing',
    'ready_for_pickup',
    'assigned',
    'picked_up',
    'delivered',
    'cancelled',
    'rejected',
  ];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StaffOrdersBloc>().state;
    final loading =
        state.status == StaffOrdersStatus.initial ||
        state.status == StaffOrdersStatus.loading;
    return Scaffold(
      appBar: AppBar(title: const Text('Pedidos')),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              scrollDirection: Axis.horizontal,
              itemCount: _statuses.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
              itemBuilder: (context, index) {
                final status = _statuses[index];
                return ChoiceChip(
                  label: Text(staffOrderStatusLabel(status)),
                  selected: state.filter == status,
                  onSelected: (_) => context.read<StaffOrdersBloc>().add(
                    StaffOrdersStarted(
                      businessId: permissions.businessId!,
                      status: status,
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => context.read<StaffOrdersBloc>().add(
                StaffOrdersStarted(
                  businessId: permissions.businessId!,
                  status: state.filter,
                ),
              ),
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : state.errorMessage != null
                  ? ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Text(state.errorMessage!),
                        ),
                      ],
                    )
                  : state.orders.isEmpty
                  ? ListView(
                      children: [
                        CiervoEmptyState(
                          title: 'Sin pedidos',
                          description: 'No hay pedidos en este estado.',
                          icon: Icons.receipt_long_outlined,
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      itemCount: state.orders.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final order = state.orders[index];
                        return Card(
                          child: ListTile(
                            title: Text(
                              order.reference.isEmpty
                                  ? 'Pedido #${order.id}'
                                  : order.reference,
                            ),
                            subtitle: Text(
                              [
                                order.customerName,
                                order.deliveryAddress,
                                staffOrderStatusLabel(order.status),
                              ].where((item) => item.isNotEmpty).join('\n'),
                            ),
                            trailing: Text('\$${order.total}'),
                            onTap: () async {
                              await Navigator.of(context).push<void>(
                                MaterialPageRoute(
                                  builder: (_) => StaffOrderDetailPage(
                                    businessId: permissions.businessId!,
                                    orderId: order.id,
                                    canManage: permissions.canManageOrders,
                                  ),
                                ),
                              );
                              if (!context.mounted) return;
                              context.read<StaffOrdersBloc>().add(
                                StaffOrdersStarted(
                                  businessId: permissions.businessId!,
                                  status: context
                                      .read<StaffOrdersBloc>()
                                      .state
                                      .filter,
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
