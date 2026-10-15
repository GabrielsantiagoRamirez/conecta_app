import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../receipts/domain/entities/action_confirmation.dart';
import '../../../receipts/presentation/pages/action_confirmation_page.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../../wallet/presentation/pages/recharge_page.dart';
import '../../data/secure_shipment_repository.dart';
import '../../domain/models/secure_shipment.dart';
import '../bloc/secure_shipment_bloc.dart';
import '../widgets/shipment_status_chip.dart'
    show ShipmentStatusChip, showSecureShipmentPinModal;

class SecureShipmentDetailPage extends StatelessWidget {
  const SecureShipmentDetailPage({required this.publicId, super.key});

  final String publicId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SecureShipmentBloc(
        getIt<SecureShipmentRepository>(),
        profile: getIt<ProfileRepository>(),
        wallet: getIt<WalletRepository>(),
      )..add(SecureShipmentOpened(publicId)),
      child: _SecureShipmentDetailView(publicId: publicId),
    );
  }
}

class _SecureShipmentDetailView extends StatefulWidget {
  const _SecureShipmentDetailView({required this.publicId});

  final String publicId;

  @override
  State<_SecureShipmentDetailView> createState() =>
      _SecureShipmentDetailViewState();
}

class _SecureShipmentDetailViewState extends State<_SecureShipmentDetailView> {
  final _pinInput = TextEditingController();

  @override
  void dispose() {
    _pinInput.dispose();
    super.dispose();
  }

  SecureShipmentBloc get _bloc => context.read<SecureShipmentBloc>();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SecureShipmentBloc, SecureShipmentState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) async {
        final message = state.successMessage;
        if (state.effect == SecureShipmentEffect.failed &&
            state.errorMessage != null) {
          _showError(state.errorMessage!);
        } else if (message != null &&
            state.effect != SecureShipmentEffect.none &&
            state.effect != SecureShipmentEffect.created &&
            state.effect != SecureShipmentEffect.pins &&
            state.effect != SecureShipmentEffect.paid &&
            state.effect != SecureShipmentEffect.receipt) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
        if (state.effect == SecureShipmentEffect.accepted) {
          await _showHoldDialog();
        }
        if (state.effect == SecureShipmentEffect.insufficient &&
            state.rechargeCard != null) {
          await _offerRecharge(state.rechargeCard!);
        }
        if (state.effect == SecureShipmentEffect.validated) {
          _pinInput.clear();
        }
      },
      builder: (context, state) {
        final shipment = state.shipment;
        final loading =
            state.status == SecureShipmentStatus.initial ||
            (state.status == SecureShipmentStatus.loading && shipment == null);
        return Scaffold(
          appBar: AppBar(title: Text(widget.publicId)),
          body: loading
              ? const CiervoLoadingState(itemCount: 5)
              : state.errorMessage != null && shipment == null
              ? Center(child: Text(state.errorMessage!))
              : RefreshIndicator(
                  onRefresh: () =>
                      _bloc.run(SecureShipmentOpened(widget.publicId)),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      if (shipment!.hasActiveDispute)
                        _Banner(
                          text:
                              'Disputa activa — fondos congelados. Soporte CIERVO revisará el caso.',
                          color: Theme.of(context).colorScheme.error,
                        ),
                      CiervoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    DisplayLabels.secureShipmentStatus(
                                      shipment.statusName,
                                    ),
                                    style: Theme.of(context).textTheme.titleLarge,
                                  ),
                                ),
                                ShipmentStatusChip(
                                  statusName: shipment.statusName,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              '${shipment.currency} ${shipment.totalAmount.toStringAsFixed(0)}',
                              style: Theme.of(context).textTheme.displaySmall,
                            ),
                            if (shipment.hasActiveHold)
                              const Text('Fondos en custodia'),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _InfoSection(
                        title: 'Ruta',
                        lines: [
                          'Origen: ${shipment.originAddress}',
                          'Destino: ${shipment.destinationAddress}',
                          if (shipment.trackingNumber != null)
                            'Guía: ${shipment.trackingNumber}',
                          if (shipment.logisticsCompany != null)
                            'Transportadora: ${shipment.logisticsCompany}',
                        ],
                      ),
                      if (shipment.observations != null)
                        _InfoSection(
                          title: 'Notas',
                          lines: [shipment.observations!],
                        ),
                      const SizedBox(height: AppSpacing.lg),
                      ..._buildActions(state),
                    ],
                  ),
                ),
        );
      },
    );
  }

  List<Widget> _buildActions(SecureShipmentState state) {
    final shipment = state.shipment!;
    final role = shipment.roleFor(state.currentUserId);
    final statusKey = shipment.statusName.replaceAll('_', '').toLowerCase();
    final busy = state.busy;
    final widgets = <Widget>[];

    if (role == SecureShipmentRole.receiver &&
        statusKey.contains('pendingacceptance')) {
      widgets.addAll([
        CiervoButton(
          label: busy ? 'Procesando...' : 'Aceptar envío',
          icon: Icons.check_circle_outline,
          onPressed: busy
              ? null
              : () => _bloc.add(SecureShipmentAcceptRequested(widget.publicId)),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () => _bloc.add(SecureShipmentRejectRequested(widget.publicId)),
          icon: const Icon(Icons.cancel_outlined),
          label: const Text('Rechazar'),
        ),
      ]);
    }

    if (role == SecureShipmentRole.receiver &&
        (statusKey.contains('accepted') ||
            (statusKey.contains('pending') && !shipment.hasActiveHold))) {
      widgets.add(
        CiervoButton(
          label: 'Retener fondos en wallet',
          icon: Icons.account_balance_wallet_outlined,
          onPressed: busy ? null : _showHoldDialog,
        ),
      );
    }

    if (statusKey.contains('fundsheld') ||
        (statusKey.contains('pinsgenerated') && !shipment.pinsGenerated)) {
      widgets.add(
        CiervoButton(
          label: 'Generar mi PIN de entrega',
          icon: Icons.pin_outlined,
          onPressed: busy ? null : _generatePin,
        ),
      );
    }

    if (statusKey.contains('pinsgenerated') ||
        statusKey.contains('senderpinvalidated') ||
        statusKey.contains('receiverpinvalidated')) {
      widgets.addAll([
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _pinInput,
          keyboardType: TextInputType.number,
          maxLength: 6,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Ingresa PIN de entrega',
            counterText: '',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (role == SecureShipmentRole.sender)
          CiervoButton(
            label: 'Validar PIN emisor',
            icon: Icons.verified_outlined,
            onPressed: busy ? null : () => _validatePin('Sender'),
          ),
        if (role == SecureShipmentRole.receiver)
          CiervoButton(
            label: 'Validar PIN receptor',
            icon: Icons.verified_outlined,
            onPressed: busy ? null : () => _validatePin('Receiver'),
          ),
        TextButton(
          onPressed: busy ? null : _generatePin,
          child: const Text('Regenerar PIN'),
        ),
      ]);
    }

    if (role == SecureShipmentRole.sender &&
        (statusKey.contains('senderpinvalidated') ||
            statusKey.contains('receiverpinvalidated'))) {
      widgets.add(
        CiervoButton(
          label: 'Confirmar entrega (sync PIN)',
          icon: Icons.handshake_outlined,
          onPressed: busy
              ? null
              : () => _bloc.add(
                  SecureShipmentSynchronizeRequested(widget.publicId),
                ),
        ),
      );
    }

    if (role == SecureShipmentRole.sender &&
        statusKey.contains('deliveryconfirmed') &&
        !shipment.hasActiveDispute) {
      widgets.add(
        CiervoButton(
          label: 'Liberar pago al comercio',
          icon: Icons.payments_outlined,
          onPressed: busy ? null : _executePayment,
        ),
      );
    }

    if (statusKey.contains('paymentreleased') ||
        statusKey.contains('completed')) {
      widgets.add(
        CiervoButton(
          label: 'Ver recibo',
          icon: Icons.receipt_long_outlined,
          onPressed: busy ? null : _showReceipt,
        ),
      );
    }

    if (!shipment.hasActiveDispute &&
        !statusKey.contains('cancelled') &&
        !statusKey.contains('completed') &&
        !statusKey.contains('refunded')) {
      widgets.add(const SizedBox(height: AppSpacing.md));
      widgets.add(
        OutlinedButton.icon(
          onPressed: busy ? null : _openDispute,
          icon: const Icon(Icons.report_problem_outlined),
          label: const Text('Reportar problema'),
        ),
      );
    }

    if (role == SecureShipmentRole.sender &&
        (statusKey.contains('pendingacceptance') ||
            statusKey.contains('accepted'))) {
      widgets.add(const SizedBox(height: AppSpacing.sm));
      widgets.add(
        OutlinedButton.icon(
          onPressed: busy ? null : _cancel,
          icon: const Icon(Icons.close),
          label: const Text('Cancelar envío'),
        ),
      );
    }

    return widgets;
  }

  Future<void> _showHoldDialog() async {
    final cards = await _bloc.runFor<List<WalletCard>>(
      SecureShipmentCardsRequested(),
    );
    if (!mounted) return;
    if (cards.isEmpty) {
      _showError('Necesitas una tarjeta wallet para retener fondos.');
      return;
    }
    WalletCard? selected = cards.firstWhere(
      (card) => card.isPrimary,
      orElse: () => cards.first,
    );
    final shipment = _bloc.state.shipment;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Retener fondos'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Retendremos ${shipment?.currency ?? 'COP'} '
                '${shipment?.totalAmount.toStringAsFixed(0) ?? '0'} '
                'de tu wallet hasta confirmar la entrega.',
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<WalletCard>(
                value: selected,
                decoration: const InputDecoration(labelText: 'Tarjeta wallet'),
                items: cards
                    .map(
                      (card) => DropdownMenuItem(
                        value: card,
                        child: Text(
                          '${card.name} · ${card.availableBalance.toStringAsFixed(0)}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setLocal(() => selected = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Después'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Retener'),
            ),
          ],
        ),
      ),
    );
    final card = selected;
    if (confirmed != true || card == null || !mounted) return;
    await _bloc.run(
      SecureShipmentHoldRequested(publicId: widget.publicId, card: card),
    );
  }

  Future<void> _offerRecharge(WalletCard card) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Saldo insuficiente'),
        content: const Text(
          'Recarga tu wallet para retener el monto del envío.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Recargar'),
          ),
        ],
      ),
    );
    if (go == true && mounted) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => RechargePage(card: card)));
    }
  }

  Future<void> _generatePin() async {
    final pinResult = await _bloc.runFor<SecureShipmentPinResult?>(
      SecureShipmentGeneratePinsRequested(widget.publicId),
    );
    if (!mounted || pinResult == null) return;
    if (pinResult.pin != null && pinResult.pin!.isNotEmpty) {
      await showSecureShipmentPinModal(
        context,
        pin: pinResult.pin!,
        expiresAt: pinResult.expiresAt,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pinResult.pinHint != null
                ? 'PIN ya entregado · termina en ${pinResult.pinHint}'
                : 'PIN generado. Revisa tus notificaciones.',
          ),
        ),
      );
    }
  }

  Future<void> _validatePin(String role) async {
    await _bloc.run(
      SecureShipmentValidatePinRequested(
        publicId: widget.publicId,
        pin: _pinInput.text.trim(),
        role: role,
      ),
    );
  }

  Future<void> _executePayment() async {
    final receipt = await _bloc.runFor<Map<String, dynamic>?>(
      SecureShipmentExecutePaymentRequested(widget.publicId),
    );
    if (!mounted || receipt == null) return;
    _presentReceipt(receipt);
  }

  Future<void> _showReceipt() async {
    final receipt = await _bloc.runFor<Map<String, dynamic>?>(
      SecureShipmentReceiptRequested(widget.publicId),
    );
    if (!mounted || receipt == null) return;
    _presentReceipt(receipt);
  }

  void _presentReceipt(Map<String, dynamic> data) {
    final shipment = _bloc.state.shipment;
    final now = DateTime.now();
    showCiervoPaymentReceipt(
      context,
      confirmation: ActionConfirmation(
        title: 'Pago de envío seguro liberado',
        confirmationCode: '${data['receiptId'] ?? widget.publicId}',
        businessName: shipment?.receiverName ?? 'Envío seguro',
        amount: shipment?.totalAmount,
        currency: shipment?.currency ?? 'COP',
        status: 'Pago realizado con éxito',
        date: now.toIso8601String(),
        time: now.toIso8601String(),
        shareDescription:
            'Tu envío seguro ${widget.publicId} fue liquidado correctamente.',
      ),
    );
  }

  Future<void> _openDispute() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Abrir disputa'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Cuéntanos qué ocurrió',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Enviar'),
            ),
          ],
        );
      },
    );
    if (reason == null || reason.isEmpty || !mounted) return;
    _bloc.add(
      SecureShipmentDisputeRequested(publicId: widget.publicId, reason: reason),
    );
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar envío'),
        content: const Text(
          'Se liberará la retención de fondos si existe. ¿Continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _bloc.add(SecureShipmentCancelRequested(widget.publicId));
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.title, required this.lines});
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: CiervoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            ...lines.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(line),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color),
        ),
        child: Text(text, style: TextStyle(color: color)),
      ),
    );
  }
}
