import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/ciervo_button.dart';
import '../data/staff_orders_repository.dart';
import '../domain/staff_order.dart';
import 'bloc/staff_orders_bloc.dart';

class StaffOrderDetailPage extends StatelessWidget {
  const StaffOrderDetailPage({
    required this.businessId,
    required this.orderId,
    required this.canManage,
    super.key,
  });

  final int businessId;
  final String orderId;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StaffOrdersBloc(getIt<StaffOrdersRepository>())
        ..add(
          StaffOrderDetailStarted(businessId: businessId, orderId: orderId),
        ),
      child: _StaffOrderDetailView(orderId: orderId, canManage: canManage),
    );
  }
}

class _StaffOrderDetailView extends StatelessWidget {
  const _StaffOrderDetailView({required this.orderId, required this.canManage});

  final String orderId;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<StaffOrdersBloc, StaffOrdersState>(
      listenWhen: (previous, current) => previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final order = state.order;
        final loading =
            state.status == StaffOrdersStatus.initial ||
            state.status == StaffOrdersStatus.loading;
        return Scaffold(
          appBar: AppBar(title: Text('Pedido #$orderId')),
          body: loading
              ? const Center(child: CircularProgressIndicator())
              : state.errorMessage != null
              ? Center(child: Text(state.errorMessage!))
              : order == null
              ? const Center(child: Text('Pedido no encontrado.'))
              : RefreshIndicator(
                  onRefresh: () async => context.read<StaffOrdersBloc>().add(
                    StaffOrderDetailStarted(
                      businessId: state.businessId,
                      orderId: state.orderId,
                    ),
                  ),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      Text(
                        order.reference.isEmpty
                            ? 'Pedido #${order.id}'
                            : order.reference,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _line('Estado', staffOrderStatusLabel(order.status)),
                      _line('Cliente', order.customerName),
                      _line('Telefono', order.customerPhone),
                      _line('Direccion', order.deliveryAddress),
                      _line('Total', '\$${order.total}'),
                      if (order.notes != null) _line('Notas', order.notes!),
                      if (order.deliveryPersonName != null)
                        _line('Domiciliario', order.deliveryPersonName!),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Items',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ...order.items.map(
                        (item) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.productName),
                          subtitle: Text(
                            '${item.quantity} x \$${item.unitPrice}',
                          ),
                          trailing: Text('\$${item.totalPrice}'),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (canManage)
                        ..._actionsFor(order.status).map(
                          (action) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: CiervoButton(
                              label: action.label,
                              icon: action.icon,
                              state: state.acting
                                  ? CiervoButtonState.loading
                                  : CiervoButtonState.normal,
                              variant: action.status == 'rejected'
                                  ? CiervoButtonVariant.secondary
                                  : CiervoButtonVariant.primary,
                              onPressed: state.acting
                                  ? null
                                  : () => context.read<StaffOrdersBloc>().add(
                                      StaffOrderUpdateStatus(action.status),
                                    ),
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

  Widget _line(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Text('$label: $value'),
    );
  }

  List<_StatusAction> _actionsFor(String status) => switch (status) {
    'pending' => const [
      _StatusAction('accepted', 'Aceptar', Icons.check_circle_outline),
      _StatusAction('rejected', 'Rechazar', Icons.cancel_outlined),
    ],
    'accepted' => const [
      _StatusAction(
        'preparing',
        'Marcar en preparacion',
        Icons.soup_kitchen_outlined,
      ),
    ],
    'preparing' => const [
      _StatusAction(
        'ready_for_pickup',
        'Marcar listo',
        Icons.inventory_2_outlined,
      ),
    ],
    'ready_for_pickup' => const [
      _StatusAction('picked_up', 'Confirmar recogida', Icons.delivery_dining),
    ],
    'picked_up' => const [
      _StatusAction('delivered', 'Marcar entregado', Icons.done_all),
    ],
    _ => const [],
  };
}

class _StatusAction {
  const _StatusAction(this.status, this.label, this.icon);

  final String status;
  final String label;
  final IconData icon;
}
