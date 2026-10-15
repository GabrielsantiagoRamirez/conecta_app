import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/kids/selected_kid_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../bloc/customer_orders_bloc.dart';
import 'customer_order_detail_page.dart';

class CustomerOrdersPage extends StatelessWidget {
  const CustomerOrdersPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CustomerOrdersBloc(
      getIt<DeliveryRepository>(),
      kidsRepository: getIt<KidsRepository>(),
      walletRepository: getIt<WalletRepository>(),
      paymentsRepository: getIt<PaymentsRepository>(),
      selectedKidContext: getIt<SelectedKidContext>(),
    )..add(CustomerOrdersStarted()),
    child: const _CustomerOrdersView(),
  );
}

class _CustomerOrdersView extends StatelessWidget {
  const _CustomerOrdersView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mis pedidos')),
      body: BlocBuilder<CustomerOrdersBloc, CustomerOrdersState>(
        builder: (context, state) {
          if (state.showListSpinner) {
            return const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: () {
              final completer = Completer<void>();
              context.read<CustomerOrdersBloc>().add(
                CustomerOrdersStarted(showLoading: false, completer: completer),
              );
              return completer.future;
            },
            child: state.orders.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      CiervoEmptyState(
                        title: 'Sin pedidos',
                        description:
                            state.errorMessage ??
                            'Tus pedidos apareceran aqui.',
                        icon: Icons.receipt_long_outlined,
                      ),
                    ],
                  )
                : ListView.separated(
                    itemCount: state.orders.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final order = state.orders[index];
                      return ListTile(
                        leading: const Icon(Icons.local_shipping_outlined),
                        title: Text(order.businessName),
                        subtitle: Text(
                          [
                            if ((order.reference ?? '').isNotEmpty)
                              order.reference!,
                            deliveryStatusLabel(order.status),
                          ].join(' - '),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  CustomerOrderDetailPage(orderId: order.id),
                            ),
                          );
                          if (!context.mounted) return;
                          context.read<CustomerOrdersBloc>().add(
                            CustomerOrdersStarted(showLoading: false),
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
