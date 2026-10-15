import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../receipts/domain/entities/action_confirmation.dart';
import '../../../receipts/presentation/pages/action_confirmation_page.dart';
import '../../domain/entities/universal_nfc_payment.dart';
import '../../domain/repositories/universal_nfc_repository.dart';
import '../bloc/universal_nfc_bloc.dart';
import '../utils/nfc_payment_ui.dart';

class UniversalNfcSessionPage extends StatelessWidget {
  const UniversalNfcSessionPage({
    required this.payment,
    required this.merchantLabel,
    super.key,
  });

  final UniversalNfcPayment payment;
  final String merchantLabel;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => UniversalNfcSessionBloc(
        getIt<UniversalNfcRepository>(),
        payment: payment,
        merchantLabel: merchantLabel,
      )..add(UniversalNfcSessionStarted()),
      child: const _UniversalNfcSessionView(),
    );
  }
}

class _UniversalNfcSessionView extends StatelessWidget {
  const _UniversalNfcSessionView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<UniversalNfcSessionBloc, UniversalNfcSessionState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        switch (state.effect) {
          case UniversalNfcSessionEffect.approved:
            _onSuccess(context, state);
          case UniversalNfcSessionEffect.failed:
            final message = state.message ?? 'No se pudo completar el pago.';
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(message)));
            Navigator.of(context).pop(false);
          case UniversalNfcSessionEffect.cancelled:
            Navigator.of(context).pop(false);
          case UniversalNfcSessionEffect.confirmFailed:
            final message = state.message;
            if (message != null && message.isNotEmpty) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(message)));
            }
          case UniversalNfcSessionEffect.none:
            break;
        }
      },
      builder: (context, state) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final accent = isDark ? AppColors.primary : theme.colorScheme.primary;
        final payment = state.payment;
        final qrToken = payment.qrToken;
        final statusLabel = NfcPaymentUi.statusLabel(payment.status);
        final bloc = context.read<UniversalNfcSessionBloc>();

        return Scaffold(
          appBar: AppBar(
            title: Text(statusLabel),
            actions: [
              TextButton(
                onPressed: state.cancelling || state.finished
                    ? null
                    : () => bloc.add(UniversalNfcSessionCancelRequested()),
                child: state.cancelling
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Cancelar'),
              ),
            ],
          ),
          body: ListView(
            padding: pagePaddingOf(context),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: maxContentWidthOf(context),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CiervoCard(
                        showGradientOverlay: isDark,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.merchantLabel,
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              NfcPaymentUi.formatMoney(
                                payment.total ?? payment.amount,
                                payment.currency,
                              ),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(statusLabel, style: theme.textTheme.bodyMedium),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      if (payment.isPendingParentApproval)
                        _waitingPanel(
                          context,
                          icon: Icons.family_restroom_outlined,
                          title: 'Esperando aprobación del tutor',
                          subtitle:
                              'Tu tutor recibirá una notificación para autorizar este pago.',
                        )
                      else if (payment.isPendingNfcTap) ...[
                        Icon(Icons.nfc, size: 88, color: accent),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          Platform.isIOS
                              ? 'Acerca tu celular al datáfono o muestra el código QR.'
                              : 'Acerca tu celular al datáfono. Si no funciona, usa el QR.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (qrToken.isNotEmpty)
                          Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: theme.shadowColor.withValues(
                                      alpha: 0.12,
                                    ),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: QrImageView(data: qrToken, size: 220),
                              ),
                            ),
                          )
                        else
                          const CiervoCard(
                            child: Text('Generando token de sesión...'),
                          ),
                        const SizedBox(height: AppSpacing.lg),
                        CiervoButton(
                          label: state.confirming
                              ? 'Confirmando...'
                              : 'Ya acerqué mi celular',
                          icon: Icons.check_circle_outline,
                          state: state.confirming
                              ? CiervoButtonState.loading
                              : CiervoButtonState.normal,
                          onPressed: state.confirming || state.finished
                              ? null
                              : () => bloc.add(
                                  UniversalNfcSessionConfirmRequested(),
                                ),
                        ),
                      ] else
                        _waitingPanel(
                          context,
                          icon: Icons.hourglass_top_outlined,
                          title: 'Procesando pago',
                          subtitle: 'Mantén esta pantalla abierta un momento.',
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _onSuccess(BuildContext context, UniversalNfcSessionState state) {
    final payment = state.payment;
    final now = DateTime.now();
    showCiervoPaymentReceipt(
      context,
      confirmation: ActionConfirmation(
        title: 'Pago NFC confirmado',
        confirmationCode: payment.receiptId ?? payment.paymentIntentId,
        businessName: payment.merchantName ?? state.merchantLabel,
        amount: payment.total ?? payment.amount,
        currency: payment.currency,
        status: 'Pago realizado con éxito',
        date: now.toIso8601String(),
        time: now.toIso8601String(),
        shareDescription: 'Pagaste con Tap Pay en CIERVO.',
      ),
      onDone: () {
        Navigator.of(context).pop();
        Navigator.of(context).pop(true);
      },
    );
  }

  Widget _waitingPanel(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(icon, size: 72, color: theme.colorScheme.secondary),
        const SizedBox(height: AppSpacing.md),
        Text(
          title,
          style: theme.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.lg),
        const CircularProgressIndicator(),
      ],
    );
  }
}
