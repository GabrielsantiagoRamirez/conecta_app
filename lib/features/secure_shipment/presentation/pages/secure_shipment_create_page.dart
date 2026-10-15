import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../users/presentation/pages/user_search_page.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../data/secure_shipment_repository.dart';
import '../bloc/secure_shipment_bloc.dart';
import 'secure_shipment_detail_page.dart';

class SecureShipmentCreatePage extends StatelessWidget {
  const SecureShipmentCreatePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SecureShipmentBloc(
        getIt<SecureShipmentRepository>(),
        profile: getIt<ProfileRepository>(),
        wallet: getIt<WalletRepository>(),
      ),
      child: const _SecureShipmentCreateView(),
    );
  }
}

class _SecureShipmentCreateView extends StatefulWidget {
  const _SecureShipmentCreateView();

  @override
  State<_SecureShipmentCreateView> createState() =>
      _SecureShipmentCreateViewState();
}

class _SecureShipmentCreateViewState extends State<_SecureShipmentCreateView> {
  final _origin = TextEditingController();
  final _destination = TextEditingController();
  final _product = TextEditingController();
  final _shipping = TextEditingController();
  final _insurance = TextEditingController();
  final _tax = TextEditingController();
  final _commission = TextEditingController();
  final _total = TextEditingController();
  final _tracking = TextEditingController();
  final _carrier = TextEditingController();
  final _notes = TextEditingController();
  final String _currency = CountryRegistration.currencyForCountry(
    CountryRegistration.defaultCountryCode(),
  );

  @override
  void dispose() {
    _origin.dispose();
    _destination.dispose();
    _product.dispose();
    _shipping.dispose();
    _insurance.dispose();
    _tax.dispose();
    _commission.dispose();
    _total.dispose();
    _tracking.dispose();
    _carrier.dispose();
    _notes.dispose();
    super.dispose();
  }

  double? _parse(String text) {
    final value = double.tryParse(text.replaceAll(',', '').trim());
    return value != null && value > 0 ? value : null;
  }

  void _recalculateTotal() {
    final parts = [
      _parse(_product.text),
      _parse(_shipping.text),
      _parse(_insurance.text),
      _parse(_tax.text),
      _parse(_commission.text),
    ].whereType<double>();
    final sum = parts.fold<double>(0, (a, b) => a + b);
    if (sum > 0) {
      _total.text = sum.toStringAsFixed(0);
    }
  }

  Future<void> _pickReceiver() async {
    final userId = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const UserSearchPage(selectMode: true)),
    );
    if (userId == null || !mounted) return;
    context.read<SecureShipmentBloc>().add(
      SecureShipmentReceiverPicked(userId: userId, name: 'Contacto CIERVO'),
    );
  }

  Future<void> _submit(SecureShipmentState state) async {
    await context.read<SecureShipmentBloc>().run(
      SecureShipmentCreateRequested(
        originAddress: _origin.text.trim(),
        destinationAddress: _destination.text.trim(),
        totalAmount: _parse(_total.text),
        receiverUserId: state.receiverUserId,
        receiverName: state.receiverName,
        productValue: _parse(_product.text),
        shippingValue: _parse(_shipping.text),
        insuranceValue: _parse(_insurance.text),
        taxValue: _parse(_tax.text),
        commissionValue: _parse(_commission.text),
        logisticsCompany: _carrier.text.trim(),
        trackingNumber: _tracking.text.trim(),
        observations: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SecureShipmentBloc, SecureShipmentState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        final shipment = state.shipment;
        if (state.effect == SecureShipmentEffect.created && shipment != null) {
          Navigator.of(context).pop(true);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  SecureShipmentDetailPage(publicId: shipment.publicId),
            ),
          );
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Nuevo envío seguro')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                CiervoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Protege tu venta',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const Text(
                        'El comprador retiene el pago en su wallet hasta confirmar la entrega con PIN dual.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Comprador / receptor'),
                  subtitle: Text(
                    state.receiverName ?? 'Busca un contacto en CIERVO',
                  ),
                  trailing: const Icon(Icons.person_search_outlined),
                  onTap: _pickReceiver,
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _origin,
                  decoration: const InputDecoration(
                    labelText: 'Dirección de origen',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _destination,
                  decoration: const InputDecoration(
                    labelText: 'Dirección de destino',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Desglose del monto',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                _MoneyField(
                  controller: _product,
                  label: 'Valor producto',
                  onChanged: _recalculateTotal,
                ),
                _MoneyField(
                  controller: _shipping,
                  label: 'Envío',
                  onChanged: _recalculateTotal,
                ),
                _MoneyField(
                  controller: _insurance,
                  label: 'Seguro',
                  onChanged: _recalculateTotal,
                ),
                _MoneyField(
                  controller: _tax,
                  label: 'Impuestos',
                  onChanged: _recalculateTotal,
                ),
                _MoneyField(
                  controller: _commission,
                  label: 'Comisión',
                  onChanged: _recalculateTotal,
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _total,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Total ($_currency)',
                    prefixText: '\$ ',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: _carrier,
                  decoration: const InputDecoration(
                    labelText: 'Transportadora (opcional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _tracking,
                  decoration: const InputDecoration(
                    labelText: 'Guía / tracking (opcional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _notes,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notas (opcional)',
                  ),
                ),
                if (state.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    state.errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                CiervoButton(
                  label: state.busy ? 'Creando envío...' : 'Crear envío seguro',
                  icon: Icons.verified_user_outlined,
                  onPressed: state.busy ? null : () => _submit(state),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MoneyField extends StatelessWidget {
  const _MoneyField({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label, prefixText: '\$ '),
        onChanged: (_) => onChanged(),
      ),
    );
  }
}
