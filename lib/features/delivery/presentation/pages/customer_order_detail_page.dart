import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/kids/selected_kid_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../../wallet/presentation/pages/nfc_pay_session_page.dart';
import '../../../wallet/presentation/utils/nfc_navigation.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../../../receipts/domain/entities/action_confirmation.dart';
import '../../../receipts/presentation/pages/action_confirmation_page.dart';
import '../bloc/customer_orders_bloc.dart';
import 'delivery_chat_page.dart';
import '../widgets/delivery_route_map.dart';

class CustomerOrderDetailPage extends StatelessWidget {
  const CustomerOrderDetailPage({required this.orderId, super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CustomerOrdersBloc(
      getIt<DeliveryRepository>(),
      kidsRepository: getIt<KidsRepository>(),
      walletRepository: getIt<WalletRepository>(),
      paymentsRepository: getIt<PaymentsRepository>(),
      selectedKidContext: getIt<SelectedKidContext>(),
    )..add(CustomerOrderDetailStarted(orderId)),
    child: _CustomerOrderDetailView(orderId: orderId),
  );
}

class _CustomerOrderDetailView extends StatelessWidget {
  const _CustomerOrderDetailView({required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    final blocState = context.watch<CustomerOrdersBloc>().state;
    final order = blocState.order;
    final busy = blocState.busy;
    final errorMessage = blocState.errorMessage;
    final trackedLat = blocState.trackedCourierLat;
    final trackedLng = blocState.trackedCourierLng;
    return BlocListener<CustomerOrdersBloc, CustomerOrdersState>(
      listenWhen: (previous, current) =>
          previous.notice?.nonce != current.notice?.nonce,
      listener: _onNotice,
      child: Scaffold(
        appBar: AppBar(title: Text('Pedido #$orderId')),
        body: order == null
            ? Center(
                child: errorMessage == null
                    ? const CircularProgressIndicator()
                    : Text(errorMessage),
              )
            : Stack(
                children: [
                  RefreshIndicator(
                    onRefresh: () {
                      final completer = Completer<void>();
                      context.read<CustomerOrdersBloc>().add(
                        CustomerOrderDetailStarted(
                          orderId,
                          completer: completer,
                        ),
                      );
                      return completer.future;
                    },
                    child: ListView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        if (order.isTrackableOnMap &&
                            (order.deliveryLatitude != null ||
                                order.pickupLatitude != null ||
                                trackedLat != null))
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.lg,
                            ),
                            child: CiervoCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Seguimiento en vivo',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  DeliveryRouteMap(
                                    height: 240,
                                    pickup: _latLng(
                                      order.pickupLatitude,
                                      order.pickupLongitude,
                                    ),
                                    delivery: _latLng(
                                      order.deliveryLatitude,
                                      order.deliveryLongitude,
                                    ),
                                    courier: _latLng(
                                      trackedLat ?? order.courierLatitude,
                                      trackedLng ?? order.courierLongitude,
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
                              if ((order.reference ?? '').isNotEmpty)
                                Text('Referencia: ${order.reference}'),
                              if (order.fulfillmentType != null)
                                Text(
                                  order.isPickup
                                      ? 'Retiro en local'
                                      : 'Domicilio',
                                ),
                              Text(
                                'Estado: ${deliveryStatusLabel(order.status)}',
                              ),
                              Text(
                                'Pago: ${deliveryPaymentStatusLabel(order.paymentStatus)}',
                              ),
                              if (order.isCashOnDelivery)
                                const Text('Cobro en efectivo al entregar'),
                              if (order.customerName != null)
                                Text('Cliente: ${order.customerName}'),
                              if (order.userCiervoCode != null)
                                Text('Ciervo ID: ${order.userCiervoCode}'),
                              if (order.deliveryAddress.isNotEmpty)
                                Text('Entrega: ${order.deliveryAddress}'),
                              if (order.productsSubtotal != null)
                                Text(
                                  'Subtotal productos: ${order.currency ?? 'COP'} ${order.productsSubtotal!.toStringAsFixed(0)}',
                                ),
                              if (order.deliveryFee != null)
                                Text(
                                  'Domicilio: ${order.currency ?? 'COP'} ${order.deliveryFee!.toStringAsFixed(0)}',
                                ),
                              if (order.totalAmount != null)
                                Text(
                                  'Total a pagar: ${order.currency ?? 'COP'} ${order.totalAmount!.toStringAsFixed(0)}',
                                ),
                            ],
                          ),
                        ),
                        if (order.items.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.lg),
                          CiervoCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Items',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                ...order.items.map(
                                  (item) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(item.productName),
                                    subtitle: Text(
                                      'Cantidad: ${item.quantity}',
                                    ),
                                    trailing: Text(
                                      'COP ${item.totalPrice.toStringAsFixed(0)}',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (order.needsPayment) ...[
                          const SizedBox(height: AppSpacing.lg),
                          if (getIt<SelectedKidContext>().isActive) ...[
                            CiervoButton(
                              label: 'Pagar con Wallet Kids',
                              icon: Icons.child_care_outlined,
                              onPressed: busy
                                  ? null
                                  : () => _pay(context, 'KidsWallet'),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                          CiervoButton(
                            label: 'Pagar con Wallet',
                            icon: Icons.account_balance_wallet_outlined,
                            onPressed: busy
                                ? null
                                : () => _pay(context, 'wallet'),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          CiervoButton(
                            label: 'Pagar con Mercado Pago',
                            icon: Icons.open_in_new,
                            variant: CiervoButtonVariant.secondary,
                            onPressed: busy
                                ? null
                                : () => _pay(context, 'mercadopago'),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          CiervoButton(
                            label: 'Pagar en efectivo al entregar',
                            icon: Icons.payments_outlined,
                            variant: CiervoButtonVariant.secondary,
                            onPressed: busy
                                ? null
                                : () => _pay(context, 'cash'),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          CiervoButton(
                            label: 'Pagar con NFC CIERVO',
                            icon: Icons.nfc,
                            variant: CiervoButtonVariant.secondary,
                            onPressed: busy ? null : () => _pay(context, 'nfc'),
                          ),
                        ],
                        if (order.isNfcPrepared) ...[
                          const SizedBox(height: AppSpacing.lg),
                          CiervoCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'Pago NFC preparado',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Al recibir tu pedido, activa NFC para que el domiciliario cobre '
                                  'COP ${order.totalAmount?.toStringAsFixed(0) ?? '—'}.',
                                ),
                                const SizedBox(height: AppSpacing.md),
                                CiervoButton(
                                  label: 'Acercar celular para pagar',
                                  icon: Icons.nfc,
                                  onPressed: busy
                                      ? null
                                      : () => _startDeliveryNfcSession(context),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (order.isPickup &&
                            order.isReadyForPickup &&
                            order.effectivePickupCode != null) ...[
                          const SizedBox(height: AppSpacing.lg),
                          CiervoCard(
                            child: Column(
                              children: [
                                const Text('Código para retirar en mostrador'),
                                Text(
                                  order.effectivePickupCode!,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineMedium,
                                ),
                                if (order.userCiervoCode != null)
                                  Text(
                                    'También puedes mostrar tu CIERVO ID: ${order.userCiervoCode}',
                                  ),
                                const Text(
                                  'Presenta este código cuando el comercio indique que tu pedido está listo.',
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (!order.isPickup && order.deliveryPin != null) ...[
                          const SizedBox(height: AppSpacing.lg),
                          CiervoCard(
                            child: Column(
                              children: [
                                const Text('PIN de entrega'),
                                Text(
                                  order.deliveryPin!,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineMedium,
                                ),
                                const Text(
                                  'Compartelo solo cuando recibas tu pedido.',
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (order.isDelivered) ...[
                          const SizedBox(height: AppSpacing.lg),
                          CiervoButton(
                            label: 'Dejar propina',
                            icon: Icons.volunteer_activism_outlined,
                            onPressed: busy ? null : () => _addTip(context),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          CiervoButton(
                            label: 'Solicitar devolucion',
                            icon: Icons.undo_outlined,
                            variant: CiervoButtonVariant.secondary,
                            onPressed: busy
                                ? null
                                : () => _createReturn(context),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          CiervoButton(
                            label: 'Calificar pedido',
                            icon: Icons.star_outline,
                            variant: CiervoButtonVariant.secondary,
                            onPressed: busy ? null : () => _rate(context),
                          ),
                        ],
                        if (order.conversationId
                            case final conversationId?) ...[
                          const SizedBox(height: AppSpacing.lg),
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
                        ],
                      ],
                    ),
                  ),
                  if (busy)
                    const Positioned.fill(
                      child: ColoredBox(
                        color: Color(0x55000000),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Future<void> _onNotice(
    BuildContext context,
    CustomerOrdersState state,
  ) async {
    final notice = state.notice;
    if (notice == null) return;
    if (notice.nfcError != null) {
      await handleNfcError(context, notice.nfcError!);
      return;
    }
    if (notice.nfcSession != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NfcPaySessionPage(
            session: notice.nfcSession!,
            businessName: state.order?.businessName ?? 'Delivery',
            isDelivery: true,
          ),
        ),
      );
      if (!context.mounted) return;
      context.read<CustomerOrdersBloc>().add(
        CustomerOrderDetailStarted(orderId),
      );
      return;
    }
    if (notice.showWalletReceipt) {
      final current = state.order;
      if (current == null) return;
      final userCode = await resolveCurrentCiervoUserCode();
      if (!context.mounted) return;
      await showCiervoPaymentReceipt(
        context,
        confirmation: ActionConfirmation(
          title: 'Pago de domicilio confirmado',
          confirmationCode:
              current.reference ??
              current.confirmation?.confirmationCode ??
              current.id,
          userCiervoCode:
              current.userCiervoCode ??
              current.confirmation?.userCiervoCode ??
              userCode,
          businessName: current.businessName,
          amount: current.totalAmount,
          currency: current.currency ?? 'COP',
          status: 'Pago realizado con éxito',
          publicReceiptUrl:
              current.publicUrl ?? current.confirmation?.publicReceiptUrl,
          shareDescription:
              '¡Gracias por confiar en CIERVO! Tu entretenimiento, nuestra misión.',
        ),
        referenceLabel: 'Pedido',
        referenceValue: current.reference ?? current.id,
      );
      return;
    }
    if (notice.message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(notice.message!)));
    }
  }

  void _pay(BuildContext context, String method) {
    context.read<CustomerOrdersBloc>().add(
      CustomerOrderPayRequested(orderId: orderId, method: method),
    );
  }

  void _startDeliveryNfcSession(BuildContext context) {
    context.read<CustomerOrdersBloc>().add(CustomerOrderNfcRequested(orderId));
  }

  Future<void> _addTip(BuildContext context) async {
    final amountController = TextEditingController();
    final amount = await showDialog<double?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Propina'),
        content: TextField(
          controller: amountController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Monto (COP)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(
              context,
            ).pop(double.tryParse(amountController.text.replaceAll(',', '.'))),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (amount == null || amount <= 0 || !context.mounted) return;
    context.read<CustomerOrdersBloc>().add(
      CustomerOrderTipRequested(orderId: orderId, amount: amount),
    );
  }

  Future<void> _createReturn(BuildContext context) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Solicitar devolucion'),
        content: TextField(
          controller: reasonController,
          decoration: const InputDecoration(labelText: 'Motivo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (confirmed != true ||
        reasonController.text.trim().isEmpty ||
        !context.mounted) {
      return;
    }
    context.read<CustomerOrdersBloc>().add(
      CustomerOrderReturnRequested(
        orderId: orderId,
        reason: reasonController.text.trim(),
      ),
    );
  }

  Future<void> _rate(BuildContext context) async {
    int rating = 5;
    final commentController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Calificar pedido'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Slider(
                value: rating.toDouble(),
                min: 1,
                max: 5,
                divisions: 4,
                label: '$rating',
                onChanged: (value) =>
                    setDialogState(() => rating = value.round()),
              ),
              TextField(
                controller: commentController,
                decoration: const InputDecoration(labelText: 'Comentario'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Enviar'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    context.read<CustomerOrdersBloc>().add(
      CustomerOrderRateRequested(
        orderId: orderId,
        rating: rating,
        comment: commentController.text,
      ),
    );
  }
}

LatLng? _latLng(double? lat, double? lng) =>
    lat != null && lng != null ? LatLng(lat, lng) : null;
