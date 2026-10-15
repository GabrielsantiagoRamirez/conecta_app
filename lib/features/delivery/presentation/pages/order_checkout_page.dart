import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/kids/selected_kid_context.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/location/app_location.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/commerce_purchase_splash.dart';
import '../../../place_detail/data/business_detail_repository.dart';
import '../../../users/domain/entities/user_search_result.dart';
import '../../../users/presentation/pages/user_search_page.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../bloc/order_checkout_bloc.dart';
import '../pages/customer_order_detail_page.dart';
import '../widgets/delivery_address_map_picker.dart';

/// Checkout unificado: retiro en local o delivery con cotización real del backend.
class OrderCheckoutPage extends StatelessWidget {
  const OrderCheckoutPage({
    required this.businessId,
    required this.businessName,
    required this.products,
    required this.initialLocation,
    this.initialFulfillment,
    this.deliveryAvailability,
    super.key,
  });

  final String businessId;
  final String businessName;
  final List<BusinessProduct> products;
  final AppLocation initialLocation;
  final OrderFulfillmentType? initialFulfillment;
  final DeliveryAvailability? deliveryAvailability;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => OrderCheckoutBloc(
      getIt<DeliveryRepository>(),
      initialFulfillment: initialFulfillment,
    ),
    child: _OrderCheckoutView(
      businessId: businessId,
      businessName: businessName,
      products: products,
      initialLocation: initialLocation,
      deliveryAvailability: deliveryAvailability,
    ),
  );
}

class _OrderCheckoutView extends StatefulWidget {
  const _OrderCheckoutView({
    required this.businessId,
    required this.businessName,
    required this.products,
    required this.initialLocation,
    this.deliveryAvailability,
  });

  final String businessId;
  final String businessName;
  final List<BusinessProduct> products;
  final AppLocation initialLocation;
  final DeliveryAvailability? deliveryAvailability;

  @override
  State<_OrderCheckoutView> createState() => _OrderCheckoutViewState();
}

class _OrderCheckoutViewState extends State<_OrderCheckoutView> {
  final _notesController = TextEditingController();
  final _quantities = <String, int>{};
  late LatLng _selectedPosition;
  String _address = '';
  UserSearchResult? _recipient;
  bool _useRecipientAddress = false;

  OrderCheckoutState get _checkout => context.read<OrderCheckoutBloc>().state;

  @override
  void initState() {
    super.initState();
    _selectedPosition = LatLng(
      widget.initialLocation.latitude,
      widget.initialLocation.longitude,
    );
    for (final product in widget.products) {
      _quantities[product.id] = 0;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshQuote());
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  List<DeliveryOrderItemRequest> get _selectedItems => _quantities.entries
      .where((entry) => entry.value > 0)
      .map(
        (entry) => DeliveryOrderItemRequest(
          productId: entry.key,
          quantity: entry.value,
        ),
      )
      .toList();

  void _refreshQuote() {
    context.read<OrderCheckoutBloc>().add(
      OrderCheckoutQuoteRequested(
        businessId: widget.businessId,
        businessName: widget.businessName,
        items: _selectedItems,
        latitude: _selectedPosition.latitude,
        longitude: _selectedPosition.longitude,
        products: widget.products,
        availability: widget.deliveryAvailability,
      ),
    );
  }

  Future<void> _submit() async {
    final checkout = _checkout;
    final items = _selectedItems;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona al menos un producto.')),
      );
      return;
    }

    final fulfillment = checkout.fulfillment;
    final option = checkout.selectedOption;
    if (fulfillment == null || option == null || !option.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            option?.reason ?? 'Esta opción de entrega no está disponible.',
          ),
        ),
      );
      return;
    }

    final address = _address.trim();
    if (fulfillment == OrderFulfillmentType.delivery && address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Confirma la dirección de entrega.')),
      );
      return;
    }

    final fulfillmentLabel = fulfillment == OrderFulfillmentType.pickup
        ? 'Retiro en ${widget.businessName}'
        : 'Domicilio a: $address';

    final order = await runCommercePurchaseWithSplash<DeliveryOrder>(
      context: context,
      purchase: () {
        final event = OrderCheckoutSubmitted(
          businessId: widget.businessId,
          fulfillment: fulfillment,
          items: items,
          latitude: _selectedPosition.latitude,
          longitude: _selectedPosition.longitude,
          legacyDeliveryContract: checkout.legacyDeliveryOnly,
          deliveryAddress: fulfillment == OrderFulfillmentType.delivery
              ? address
              : null,
          notes: _notesController.text,
          childProfileId: getIt<SelectedKidContext>().kidId,
          recipientUserId: int.tryParse(_recipient?.userId ?? ''),
          recipientCiervoUserCode: _recipient?.ciervoUserCode,
          useRecipientDefaultAddress: _useRecipientAddress,
        );
        context.read<OrderCheckoutBloc>().add(event);
        return event.completer.future;
      },
      buildReceipt: (value) => CommercePurchaseReceipt.fromOrder(
        value,
        fulfillmentLabel: fulfillmentLabel,
      ),
    );

    if (!mounted) return;
    if (order == null) return;

    Navigator.of(context).pop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerOrderDetailPage(orderId: order.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final checkout = context.watch<OrderCheckoutBloc>().state;
    final option = checkout.selectedOption;
    final quote = checkout.quote;
    final pickupQuote = quote?.pickup;
    final deliveryQuote = quote?.delivery;
    final fulfillment = checkout.fulfillment;
    final pickupAvailable =
        !checkout.legacyDeliveryOnly && quote?.pickup?.available == true;
    final deliveryAvailable = quote?.delivery?.available == true;

    return Scaffold(
      appBar: AppBar(title: Text('Pedido · ${widget.businessName}')),
      body: ListView(
        padding: pagePaddingOf(context),
        children: [
          Text('Tu pedido', style: AppTextStyles.title),
          const SizedBox(height: AppSpacing.sm),
          ...widget.products.map(_quantityTile),
          const SizedBox(height: AppSpacing.lg),
          Text('¿Cómo lo recibes?', style: AppTextStyles.title),
          const SizedBox(height: AppSpacing.sm),
          if (checkout.quoting)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            if (pickupAvailable)
              _FulfillmentCard(
                selected: fulfillment == OrderFulfillmentType.pickup,
                title: 'Retiro en local',
                subtitle: pickupQuote == null
                    ? 'Sin costo de envío'
                    : DisplayFormatters.formatMoney(
                        pickupQuote.total,
                        currency: pickupQuote.currency,
                      ),
                detail: 'Sin costo de envío',
                icon: Icons.storefront_outlined,
                onTap: () => context.read<OrderCheckoutBloc>().add(
                  const OrderCheckoutFulfillmentSelected(
                    OrderFulfillmentType.pickup,
                  ),
                ),
              ),
            if (deliveryAvailable) ...[
              const SizedBox(height: AppSpacing.sm),
              _FulfillmentCard(
                selected: fulfillment == OrderFulfillmentType.delivery,
                title: 'Domicilio',
                subtitle: deliveryQuote == null
                    ? 'Con costo de envío'
                    : DisplayFormatters.formatMoney(
                        deliveryQuote.total,
                        currency: deliveryQuote.currency,
                      ),
                detail: deliveryQuote == null
                    ? null
                    : 'Subtotal ${DisplayFormatters.formatMoney(deliveryQuote.productSubtotal, currency: deliveryQuote.currency)} + envío ${DisplayFormatters.formatMoney(deliveryQuote.deliveryFee, currency: deliveryQuote.currency)}',
                icon: Icons.delivery_dining_outlined,
                onTap: () => context.read<OrderCheckoutBloc>().add(
                  const OrderCheckoutFulfillmentSelected(
                    OrderFulfillmentType.delivery,
                  ),
                ),
              ),
            ],
            if (checkout.quoteError != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                checkout.quoteError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (!pickupAvailable &&
                !deliveryAvailable &&
                _selectedItems.isNotEmpty)
              Text(
                quote?.pickup?.reason ??
                    quote?.delivery?.reason ??
                    'No hay opciones de entrega disponibles para este pedido.',
              ),
          ],
          if (fulfillment == OrderFulfillmentType.delivery) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('¿Dónde entregamos?', style: AppTextStyles.title),
            const SizedBox(height: AppSpacing.sm),
            DeliveryAddressMapPicker(
              initialPosition: _selectedPosition,
              onChanged: (position, address) {
                setState(() {
                  _selectedPosition = position;
                  _address = address;
                });
                _refreshQuote();
              },
            ),
          ],
          if (option != null && option.available) ...[
            const SizedBox(height: AppSpacing.lg),
            CiervoCard(
              child: Column(
                children: [
                  _AmountRow(
                    label: 'Subtotal productos',
                    value: DisplayFormatters.formatMoney(
                      option.productSubtotal,
                      currency: option.currency,
                    ),
                  ),
                  if (option.deliveryFee > 0) ...[
                    const SizedBox(height: AppSpacing.xs),
                    _AmountRow(
                      label: 'Costo domicilio',
                      value: DisplayFormatters.formatMoney(
                        option.deliveryFee,
                        currency: option.currency,
                      ),
                    ),
                  ],
                  const Divider(),
                  _AmountRow(
                    label: 'Total',
                    value: DisplayFormatters.formatMoney(
                      option.total,
                      currency: option.currency,
                    ),
                    prominent: true,
                  ),
                  if (option.estimatedMinutes != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text('Tiempo estimado: ${option.estimatedMinutes} min'),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _notesController,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: fulfillment == OrderFulfillmentType.pickup
                  ? 'Notas para el comercio (opcional)'
                  : 'Notas para el domiciliario (opcional)',
            ),
          ),
          if (getIt<SelectedKidContext>().kidId == null) ...[
            const SizedBox(height: AppSpacing.md),
            Text('¿Es para alguien más?', style: AppTextStyles.title),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await Navigator.of(context)
                    .push<UserSearchResult>(
                      MaterialPageRoute(
                        builder: (_) =>
                            const UserSearchPage(pickRecipient: true),
                      ),
                    );
                if (!mounted || picked == null) return;
                setState(() => _recipient = picked);
              },
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: Text(
                _recipient == null
                    ? 'Elegir contacto Ciervo'
                    : 'Para: ${_recipient!.fullName}',
              ),
            ),
            if (_recipient != null) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() {
                    _recipient = null;
                    _useRecipientAddress = false;
                  }),
                  child: const Text('Quitar destinatario'),
                ),
              ),
              if (fulfillment == OrderFulfillmentType.delivery)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usar dirección guardada del contacto'),
                  value: _useRecipientAddress,
                  onChanged: (value) =>
                      setState(() => _useRecipientAddress = value),
                ),
            ],
          ],
          const SizedBox(height: AppSpacing.xl),
          CiervoButton(
            label: checkout.submitting
                ? 'Procesando pedido…'
                : 'Confirmar y pagar',
            icon: Icons.shopping_bag_outlined,
            state: checkout.submitting || checkout.quoting
                ? CiervoButtonState.loading
                : CiervoButtonState.normal,
            onPressed: checkout.submitting || checkout.quoting ? null : _submit,
          ),
        ],
      ),
    );
  }

  Widget _quantityTile(BusinessProduct product) {
    final quantity = _quantities[product.id] ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: CiervoCard(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(product.name),
          subtitle: Text(DisplayFormatters.formatMoney(product.price)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: quantity == 0
                    ? null
                    : () {
                        setState(() => _quantities[product.id] = quantity - 1);
                        _refreshQuote();
                      },
              ),
              SizedBox(width: 24, child: Center(child: Text('$quantity'))),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () {
                  setState(() => _quantities[product.id] = quantity + 1);
                  _refreshQuote();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FulfillmentCard extends StatelessWidget {
  const _FulfillmentCard({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.detail,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final String? detail;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? colorScheme.primaryContainer.withValues(alpha: 0.45)
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(icon, color: selected ? colorScheme.primary : null),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    Text(subtitle),
                    if (detail != null)
                      Text(
                        detail!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle, color: colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.value,
    this.prominent = false,
  });

  final String label;
  final String value;
  final bool prominent;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: prominent ? Theme.of(context).textTheme.titleMedium : null,
        ),
      ),
      Text(
        value,
        style: prominent
            ? Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
            : null,
      ),
    ],
  );
}
