import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../loyalty/loyalty_purchase_helper.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../receipts/domain/entities/action_confirmation.dart';
import '../../../receipts/presentation/pages/action_confirmation_page.dart';
import '../../domain/entities/nfc_models.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../bloc/nfc_pay_session_bloc.dart';

class NfcPaySessionPage extends StatelessWidget {
  const NfcPaySessionPage({
    required this.session,
    required this.businessName,
    this.isDelivery = false,
    super.key,
  });

  final NfcSession session;
  final String businessName;
  final bool isDelivery;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          NfcPaySessionBloc(getIt<WalletRepository>(), session: session)
            ..add(const NfcPaySessionStarted()),
      child: _NfcPaySessionView(
        businessName: businessName,
        isDelivery: isDelivery,
        initialSession: session,
      ),
    );
  }
}

class _NfcPaySessionView extends StatefulWidget {
  const _NfcPaySessionView({
    required this.businessName,
    required this.isDelivery,
    required this.initialSession,
  });

  final String businessName;
  final bool isDelivery;
  final NfcSession initialSession;

  @override
  State<_NfcPaySessionView> createState() => _NfcPaySessionViewState();
}

class _NfcPaySessionViewState extends State<_NfcPaySessionView> {
  Timer? _countdownTimer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    final expiresAt = widget.initialSession.expiresAt;
    if (expiresAt == null) {
      _remaining = const Duration(seconds: 60);
    } else {
      _remaining = expiresAt.difference(DateTime.now());
      if (_remaining.isNegative) _remaining = Duration.zero;
    }
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_remaining.inSeconds <= 0) {
          _remaining = Duration.zero;
          _countdownTimer?.cancel();
        } else {
          _remaining -= const Duration(seconds: 1);
        }
      });
    });
  }

  void _onCompleted(NfcPaySessionState state, {required bool success}) {
    _countdownTimer?.cancel();
    if (!mounted) return;
    final session = state.session;
    if (success) {
      final now = DateTime.now();
      final amount = session.amount;
      if (amount != null && amount > 0) {
        unawaited(
          processLoyaltyAfterPurchase(
            context,
            amount: amount,
            businessId: session.businessId,
            transactionId: '${session.receiptId ?? session.id}',
          ),
        );
      }
      unawaited(
        showCiervoPaymentReceipt(
          context,
          confirmation: ActionConfirmation(
            title: widget.isDelivery
                ? 'Pago delivery NFC confirmado'
                : 'Pago NFC confirmado',
            confirmationCode: '${session.receiptId ?? session.id}',
            businessName: widget.businessName,
            amount: session.amount,
            currency: session.currency ?? 'COP',
            status: 'Pago realizado con éxito',
            date: now.toIso8601String(),
            time: now.toIso8601String(),
            shareDescription: widget.isDelivery
                ? 'Tu pedido fue pagado con NFC Trans Conecta.'
                : 'El comercio cobró correctamente tu pago NFC.',
          ),
          onDone: () {
            Navigator.of(context).pop();
            Navigator.of(context).pop(true);
          },
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La sesion NFC expiro o fue cancelada.')),
      );
      Navigator.of(context).pop(false);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<NfcPaySessionBloc, NfcPaySessionState>(
      listenWhen: (previous, current) => previous.phase != current.phase,
      listener: (context, state) {
        switch (state.phase) {
          case NfcPaySessionPhase.paid:
            _onCompleted(state, success: true);
          case NfcPaySessionPhase.closed:
            _onCompleted(state, success: false);
          case NfcPaySessionPhase.cancelled:
            _countdownTimer?.cancel();
            Navigator.of(context).pop(false);
          case NfcPaySessionPhase.active:
          case NfcPaySessionPhase.cancelling:
            break;
        }
      },
      builder: (context, state) {
        final session = state.session;
        final amount = session.amount;
        final currency = session.currency ?? 'COP';
        final seconds = _remaining.inSeconds;
        final cancelling = state.isCancelling;
        final finished = state.isFinished;
        final qrData = session.nfcPayload?.token.isNotEmpty == true
            ? session.nfcPayload!.token
            : session.token;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Acerca tu celular'),
            actions: [
              TextButton(
                onPressed: cancelling || finished
                    ? null
                    : () => context.read<NfcPaySessionBloc>().add(
                        const NfcPaySessionCancel(),
                      ),
                child: cancelling
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Cancelar'),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CiervoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.businessName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (amount != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '$currency ${amount.toStringAsFixed(0)}',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      Text('Expira en ${seconds}s'),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Icon(
                  Icons.nfc,
                  size: 96,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  Platform.isIOS
                      ? 'En iOS muestra este codigo QR al comercio si el terminal no lee NFC del celular.'
                      : 'Acerca tu celular al terminal Trans Conecta. Si no funciona, usa el codigo QR.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: QrImageView(
                    data: qrData,
                    size: 220,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const CiervoCard(
                  child: Text(
                    'Esperando confirmacion del comercio... '
                    'No cierres esta pantalla hasta que el cobro se complete.',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                CiervoButton(
                  label: 'Cancelar sesion NFC',
                  variant: CiervoButtonVariant.secondary,
                  icon: Icons.close,
                  state: cancelling
                      ? CiervoButtonState.loading
                      : CiervoButtonState.normal,
                  onPressed: cancelling || finished
                      ? null
                      : () => context.read<NfcPaySessionBloc>().add(
                          const NfcPaySessionCancel(),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
