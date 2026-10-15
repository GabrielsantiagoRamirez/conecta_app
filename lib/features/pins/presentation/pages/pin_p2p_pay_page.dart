import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/ciervo_id_qr.dart';
import '../../../../shared/lookup/person_directory_lookup.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/raw_qr_scanner_page.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../../wallet/presentation/widgets/transfer_directory_actions.dart';
import '../../data/pin_p2p_service.dart';
import '../../domain/entities/pin_p2p_result.dart';
import '../bloc/pin_p2p_bloc.dart';

class PinP2PPayPage extends StatelessWidget {
  const PinP2PPayPage({required this.card, super.key});

  final WalletCard card;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PinP2PBloc(getIt<PinP2PService>()),
      child: _PinP2PPayView(card: card),
    );
  }
}

class _PinP2PPayView extends StatefulWidget {
  const _PinP2PPayView({required this.card});

  final WalletCard card;

  @override
  State<_PinP2PPayView> createState() => _PinP2PPayViewState();
}

class _PinP2PPayViewState extends State<_PinP2PPayView> {
  final _paymentPinIdController = TextEditingController();
  final _pinController = TextEditingController();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();

  String get _currency {
    final value = widget.card.currency.trim();
    return value.isEmpty ? 'COP' : value.toUpperCase();
  }

  @override
  void dispose() {
    _paymentPinIdController.dispose();
    _pinController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  double? _parseAmount() =>
      double.tryParse(_amountController.text.replaceAll(',', '.'));

  bool _validateFields() {
    final bloc = context.read<PinP2PBloc>();
    final paymentPinId = _paymentPinIdController.text.trim();
    final pin = _pinController.text.trim();
    final amount = _parseAmount();
    if (paymentPinId.isEmpty || pin.isEmpty) {
      bloc.add(
        PinP2PNotice(
          'Busca o escanea el PIN de la otra persona y escribe su código.',
        ),
      );
      return false;
    }
    if (amount == null || amount <= 0) {
      bloc.add(PinP2PNotice('Ingresa un monto válido.'));
      return false;
    }
    if (!widget.card.canSpend(amount)) {
      bloc.add(
        PinP2PNotice(
          'Saldo disponible insuficiente '
          '($_currency ${widget.card.availableBalance.toStringAsFixed(0)}).',
        ),
      );
      return false;
    }
    return true;
  }

  Future<void> _onDirectoryAction(TransferDirectoryAction action) async {
    final bloc = context.read<PinP2PBloc>();
    bloc.add(PinP2PDirectorySelected(action));
    if (action == TransferDirectoryAction.scanQr) {
      final raw = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => const RawQrScannerPage(
            title: 'Escanear PIN o CIERVO ID',
            hint:
                'Escanea el QR de PIN Ciervo de la otra persona. Si es su CIERVO ID, pídele el QR de su PIN semanal.',
          ),
        ),
      );
      if (!mounted || raw == null) return;
      final pinId = CiervoIdQr.parsePaymentPinId(raw);
      final ciervoId = CiervoIdQr.parse(raw);
      if (pinId != null) {
        _paymentPinIdController.text = pinId;
      }
      if (ciervoId != null) {
        bloc.add(PinP2PPayerLabeled(ciervoId));
      }
      if (pinId == null && ciervoId == null) {
        bloc.add(
          PinP2PNotice(
            'No reconocimos ese QR. Pide el QR de PIN Ciervo (no el ID del negocio).',
          ),
        );
      } else if (ciervoId == null) {
        bloc.add(PinP2PNotice(null));
      }
      return;
    }

    final outcome = await PersonDirectoryLookup.handle(context, action);
    if (!mounted || outcome == null) return;
    final person = outcome.person;
    if (person == null) return;
    bloc.add(
      PinP2PPayerLabeled(
        person.subtitle.isEmpty ? person.lookup : person.subtitle,
      ),
    );
  }

  Future<void> _verify() async {
    if (!_validateFields()) return;
    await context.read<PinP2PBloc>().run(
      PinP2PVerifyRequested(
        paymentPinId: _paymentPinIdController.text.trim(),
        pin: _pinController.text.trim(),
        amount: _parseAmount(),
      ),
    );
  }

  Future<void> _pay() async {
    if (!_validateFields()) return;
    final paid = await context.read<PinP2PBloc>().runFor<PinP2PPayResult?>(
      PinP2PPayRequested(
        paymentPinId: _paymentPinIdController.text.trim(),
        pin: _pinController.text.trim(),
        amount: _parseAmount()!,
        description: _descriptionController.text,
        currency: _currency,
      ),
    );
    if (!mounted || paid == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          paid.message ??
              'Cobro realizado por $_currency '
                  '${(paid.amount ?? _parseAmount())?.toStringAsFixed(0)}.',
        ),
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PinP2PBloc, PinP2PState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Cobrar con PIN')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              CiervoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Cobra a otra persona con su PIN semanal Ciervo. Escanea su QR o búscalo; verás nombre e ID, no hace falta memorizar números.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TransferDirectoryActions(
                      selected: state.directoryAction,
                      onSelected: _onDirectoryAction,
                    ),
                    if (state.payerLabel != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        state.payerLabel!,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _paymentPinIdController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'ID del PIN (si lo ves en su QR)',
                        hintText: 'Se completa al escanear',
                        helperText:
                            'Si conoces el ID está bien. Si no, usa Escanear QR.',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _pinController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'PIN de la otra persona',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Monto ($_currency)',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Descripción (opcional)',
                      ),
                    ),
                    if (state.verifyMessage != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        state.verifyMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                    if (state.errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        state.errorMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    CiervoButton(
                      label: 'Verificar PIN',
                      icon: Icons.verified_outlined,
                      variant: CiervoButtonVariant.secondary,
                      onPressed: state.busy ? null : _verify,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoButton(
                      label: 'Cobrar',
                      icon: Icons.payments_outlined,
                      onPressed: state.busy ? null : _pay,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
