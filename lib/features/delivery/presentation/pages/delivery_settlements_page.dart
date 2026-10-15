import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../bloc/delivery_settlements_bloc.dart';

class DeliverySettlementsPage extends StatelessWidget {
  const DeliverySettlementsPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        DeliverySettlementsBloc(getIt<DeliveryRepository>())
          ..add(DeliverySettlementsStarted()),
    child: const _DeliverySettlementsView(),
  );
}

class _DeliverySettlementsView extends StatelessWidget {
  const _DeliverySettlementsView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mis liquidaciones')),
      body: BlocBuilder<DeliverySettlementsBloc, DeliverySettlementsState>(
        builder: (context, state) {
          if (state.showSpinner) {
            return const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: () {
              final completer = Completer<void>();
              context.read<DeliverySettlementsBloc>().add(
                DeliverySettlementsStarted(completer: completer),
              );
              return completer.future;
            },
            child: state.items.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      CiervoEmptyState(
                        title: 'Sin liquidaciones',
                        description:
                            state.errorMessage ??
                            'Tus ganancias apareceran aqui.',
                        icon: Icons.payments_outlined,
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: state.items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final item = state.items[index];
                      return CiervoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item.currency ?? 'COP'} ${(item.amount ?? 0).toStringAsFixed(0)}',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text('Estado: ${item.status}'),
                            if (item.orderId.isNotEmpty)
                              Text('Pedido: #${item.orderId}'),
                            if (item.createdAt != null)
                              Text(
                                'Fecha: ${item.createdAt!.toLocal().toIso8601String().substring(0, 10)}',
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}
