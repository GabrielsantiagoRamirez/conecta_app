import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../bloc/courier_delivery_bloc.dart';
import '../widgets/delivery_pricing_card.dart';
import '../widgets/delivery_route_map.dart';
import 'delivery_chat_page.dart';

class DeliveryOrderDetailPage extends StatelessWidget {
  const DeliveryOrderDetailPage({required this.orderId, super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CourierDeliveryBloc(
      getIt<DeliveryRepository>(),
      locationService: getIt<LocationService>(),
    )..add(CourierOrderDetailStarted(orderId)),
    child: _DeliveryOrderDetailView(orderId: orderId),
  );
}

class _DeliveryOrderDetailView extends StatelessWidget {
  const _DeliveryOrderDetailView({required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CourierDeliveryBloc, CourierDeliveryState>(
      listenWhen: (previous, current) =>
          previous.notice?.nonce != current.notice?.nonce,
      listener: (context, state) {
        final message = state.notice?.message;
        if (message == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      },
      builder: (context, state) {
        final order = state.order;
        return Scaffold(
          appBar: AppBar(title: Text('Pedido #$orderId')),
          body: order == null
              ? Center(
                  child: state.showSpinner
                      ? const CircularProgressIndicator()
                      : Text(state.errorMessage ?? 'Pedido no disponible.'),
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    if (order.pickupLatitude != null ||
                        order.deliveryLatitude != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                        child: CiervoCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ruta del pedido',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              DeliveryRouteMap(
                                height: 240,
                                showNavigateButtons: true,
                                pickup: _latLng(
                                  order.pickupLatitude,
                                  order.pickupLongitude,
                                ),
                                delivery: _latLng(
                                  order.deliveryLatitude,
                                  order.deliveryLongitude,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.businessName,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text('Recogida: ${order.businessAddress}'),
                          Text('Entrega: ${order.deliveryAddress}'),
                          if (order.customerName != null)
                            Text('Cliente: ${order.customerName}'),
                          Text('Estado: ${deliveryStatusLabel(order.status)}'),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    DeliveryPricingCard(
                      pricing: order.effectivePricing,
                      currency: order.currency ?? 'COP',
                      pickupPin: order.pickupPin,
                      deliveryPin: order.deliveryPin,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (order.conversationId case final conversationId?) ...[
                      CiervoButton(
                        label: 'Abrir chat de entregas',
                        icon: Icons.chat_bubble_outline,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DeliveryChatPage(
                              conversationId: conversationId,
                              title: 'Pedido #${order.id}',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    if (_actionFor(order.status) case final action?)
                      CiervoButton(
                        label: action.label,
                        icon: action.icon,
                        state: state.acting
                            ? CiervoButtonState.loading
                            : CiervoButtonState.normal,
                        onPressed: state.acting
                            ? null
                            : () => _runAction(context, action),
                      ),
                  ],
                ),
        );
      },
    );
  }

  Future<void> _runAction(BuildContext context, _DeliveryAction action) async {
    String? pin;
    if (action.needsPin) {
      pin = await _askPin(context);
      if (pin == null || pin.trim().isEmpty || !context.mounted) return;
    }
    context.read<CourierDeliveryBloc>().add(
      CourierOrderActionRequested(
        orderId: orderId,
        action: action.path,
        pin: pin?.trim(),
      ),
    );
  }

  Future<String?> _askPin(BuildContext context) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ingresa el PIN'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    controller.dispose();
    return value;
  }
}

LatLng? _latLng(double? lat, double? lng) =>
    lat != null && lng != null ? LatLng(lat, lng) : null;

_DeliveryAction? _actionFor(String status) => switch (status) {
  'CourierAssigned' => const _DeliveryAction(
    'accept',
    'Aceptar pedido',
    Icons.check,
  ),
  'Assigned' => const _DeliveryAction('accept', 'Aceptar pedido', Icons.check),
  'AcceptedByCourier' => const _DeliveryAction(
    'arrived-business',
    'Llegue al negocio',
    Icons.storefront,
  ),
  'Accepted' => const _DeliveryAction(
    'arrived-business',
    'Llegue al negocio',
    Icons.storefront,
  ),
  'ArrivedAtBusiness' => const _DeliveryAction(
    'pickup-confirm',
    'Confirmar recogida',
    Icons.pin_outlined,
    needsPin: true,
  ),
  'PickedUp' => const _DeliveryAction(
    'on-the-way',
    'Iniciar recorrido',
    Icons.route,
  ),
  'OnTheWay' => const _DeliveryAction(
    'arrived-customer',
    'Llegue al cliente',
    Icons.location_on_outlined,
  ),
  'ArrivedAtCustomer' => const _DeliveryAction(
    'deliver',
    'Confirmar entrega',
    Icons.verified_outlined,
    needsPin: true,
  ),
  _ => null,
};

class _DeliveryAction {
  const _DeliveryAction(
    this.path,
    this.label,
    this.icon, {
    this.needsPin = false,
  });

  final String path;
  final String label;
  final IconData icon;
  final bool needsPin;
}
