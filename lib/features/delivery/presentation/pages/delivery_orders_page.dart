import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../bloc/courier_delivery_bloc.dart';
import 'delivery_order_detail_page.dart';

class DeliveryOrdersPage extends StatelessWidget {
  const DeliveryOrdersPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CourierDeliveryBloc(
      getIt<DeliveryRepository>(),
      locationService: getIt<LocationService>(),
    )..add(CourierOrdersStarted()),
    child: const _DeliveryOrdersView(),
  );
}

class _DeliveryOrdersView extends StatelessWidget {
  const _DeliveryOrdersView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mis pedidos de entregas')),
      body: BlocBuilder<CourierDeliveryBloc, CourierDeliveryState>(
        builder: (context, state) {
          if (state.showSpinner) {
            return const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: () {
              final completer = Completer<void>();
              context.read<CourierDeliveryBloc>().add(
                CourierOrdersStarted(completer: completer),
              );
              return completer.future;
            },
            child: state.orders.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      if (state.errorMessage != null) Text(state.errorMessage!),
                      const CiervoEmptyState(
                        title: 'Sin pedidos asignados',
                        description: 'Los pedidos disponibles apareceran aqui.',
                        icon: Icons.local_shipping_outlined,
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    itemCount: state.orders.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final order = state.orders[index];
                      return ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.delivery_dining),
                        ),
                        title: Text('#${order.id} · ${order.businessName}'),
                        subtitle: Text(
                          '${order.businessAddress}\n${order.deliveryAddress}\n${deliveryStatusLabel(order.status)}',
                        ),
                        isThreeLine: true,
                        trailing: order.unreadCount > 0
                            ? Badge(label: Text('${order.unreadCount}'))
                            : const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  DeliveryOrderDetailPage(orderId: order.id),
                            ),
                          );
                          if (!context.mounted) return;
                          context.read<CourierDeliveryBloc>().add(
                            CourierOrdersStarted(),
                          );
                        },
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}
