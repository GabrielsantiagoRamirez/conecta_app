import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/insufficient_balance_dialog.dart';
import '../../domain/entities/wallet_card.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../bloc/nfc_pay_setup_bloc.dart';
import '../pages/nfc_pay_session_page.dart';
import '../utils/nfc_navigation.dart';

class NfcPaySetupPage extends StatefulWidget {
  const NfcPaySetupPage({
    this.initialBusinessId,
    this.initialBusinessName,
    this.initialAmount,
    this.initialWalletCardId,
    this.initialDescription,
    super.key,
  });

  final int? initialBusinessId;
  final String? initialBusinessName;
  final double? initialAmount;
  final String? initialWalletCardId;
  final String? initialDescription;

  @override
  State<NfcPaySetupPage> createState() => _NfcPaySetupPageState();
}

class _NfcPaySetupPageState extends State<NfcPaySetupPage> {
  final _businessIdController = TextEditingController();
  final _businessNameController = TextEditingController();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialBusinessId != null) {
      _businessIdController.text = '${widget.initialBusinessId}';
    }
    if (widget.initialBusinessName != null) {
      _businessNameController.text = widget.initialBusinessName!;
    }
    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      _amountController.text = widget.initialAmount!.toStringAsFixed(0);
    }
    if (widget.initialDescription != null) {
      _descriptionController.text = widget.initialDescription!;
    }
  }

  @override
  void dispose() {
    _businessIdController.dispose();
    _businessNameController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit(BuildContext context, NfcPaySetupState state) async {
    final businessId = int.tryParse(_businessIdController.text.trim());
    final businessName = _businessNameController.text.trim();
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;
    final description = _descriptionController.text.trim();
    final card = state.selectedCard;

    if (businessId == null || businessId <= 0) {
      _showError('Ingresa un ID de comercio válido.');
      return;
    }
    if (businessName.isEmpty) {
      _showError('Ingresa el nombre del comercio como referencia.');
      return;
    }
    if (amount <= 0) {
      _showError('Ingresa un monto mayor a cero.');
      return;
    }
    if (card == null) {
      _showError('Selecciona un método de pago.');
      return;
    }
    if (!card.canSpend(amount)) {
      await showInsufficientBalanceDialog(
        context,
        amount: amount,
        currency: card.currency,
        businessId: businessId,
        description:
            'No tienes saldo suficiente en Wallet Trans Conecta. Recarga tu wallet o usa tarjeta de respaldo al aprobar una solicitud de pago.',
      );
      return;
    }

    context.read<NfcPaySetupBloc>().add(
      NfcPaySetupCreate(
        walletCardId: card.id,
        businessId: businessId,
        amount: amount,
        currency: state.currency,
        description: description.isEmpty
            ? 'Pago en $businessName'
            : description,
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _paymentMethodLabel(WalletCard card) {
    final kind = card.name.toLowerCase().contains('okbus')
        ? 'Tarjeta OKBuses'
        : card.isPrimary
        ? 'Wallet Trans Conecta'
        : card.name;
    return '$kind · ${DisplayFormatters.formatMoney(card.availableBalance, currency: card.currency)}';
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NfcPaySetupBloc(getIt<WalletRepository>())
        ..add(NfcPaySetupLoad(initialWalletCardId: widget.initialWalletCardId)),
      child: BlocConsumer<NfcPaySetupBloc, NfcPaySetupState>(
        listenWhen: (previous, current) => previous.signal != current.signal,
        listener: (context, state) async {
          final session = state.session;
          if (session != null) {
            final businessId = int.tryParse(_businessIdController.text.trim());
            final businessName = _businessNameController.text.trim();
            await Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => NfcPaySessionPage(
                  session: session,
                  businessName: businessName.isEmpty
                      ? 'Comercio #${businessId ?? ''}'
                      : businessName,
                ),
              ),
            );
            return;
          }
          final error = state.actionError;
          if (error != null && context.mounted) {
            await handleNfcError(context, error);
          }
        },
        builder: (context, state) {
          final submitting = state.isSubmitting;
          return Scaffold(
            appBar: AppBar(title: const Text('Pago NFC Trans Conecta')),
            body: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : AbsorbPointer(
                    absorbing: submitting,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CiervoCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Confirma antes de acercar tu celular',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                const Text(
                                  'El pago NFC se debita de tu wallet Trans Conecta. '
                                  'La tarjeta de respaldo familiar solo aplica al aprobar solicitudes de pago.',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          TextField(
                            controller: _businessIdController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'ID comercio',
                              prefixIcon: Icon(Icons.storefront_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextField(
                            controller: _businessNameController,
                            decoration: const InputDecoration(
                              labelText: 'Nombre comercio (referencia)',
                              prefixIcon: Icon(Icons.label_outline),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextField(
                            controller: _amountController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Monto (${state.currency})',
                              prefixIcon: const Icon(Icons.attach_money),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextField(
                            controller: _descriptionController,
                            decoration: const InputDecoration(
                              labelText: 'Descripcion',
                              hintText: 'Ej: Almuerzo, entrada, producto',
                              prefixIcon: Icon(Icons.notes_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          if (state.cards.isEmpty)
                            const Text('No hay métodos de pago disponibles.')
                          else
                            DropdownButtonFormField<String>(
                              initialValue: state.selectedCard?.id,
                              decoration: const InputDecoration(
                                labelText: 'Método de pago',
                                prefixIcon: Icon(Icons.credit_card_outlined),
                              ),
                              items: state.cards
                                  .map(
                                    (card) => DropdownMenuItem(
                                      value: card.id,
                                      child: Text(_paymentMethodLabel(card)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: submitting
                                  ? null
                                  : (value) => context
                                        .read<NfcPaySetupBloc>()
                                        .add(NfcPaySetupSelectCard(value)),
                            ),
                          const SizedBox(height: AppSpacing.lg),
                          CiervoButton(
                            label: submitting
                                ? 'Preparando NFC...'
                                : 'Activar pago NFC',
                            icon: Icons.nfc,
                            state: submitting
                                ? CiervoButtonState.loading
                                : CiervoButtonState.normal,
                            onPressed: submitting
                                ? null
                                : () => _submit(context, state),
                          ),
                        ],
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}
