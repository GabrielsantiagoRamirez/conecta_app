import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_qr_view.dart';
import '../../data/payment_engine_repository.dart';
import '../../domain/payment_engine_models.dart';
import '../bloc/payment_engine_bloc.dart';
import '../payment_engine_nfc.dart';

class PaymentEngineSharePage extends StatelessWidget {
  const PaymentEngineSharePage({required this.request, super.key});

  final PaymentEngineRequest request;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentEngineBloc(
        getIt<PaymentEngineRepository>(),
        request: request,
      ),
      child: const _PaymentEngineShareView(),
    );
  }
}

class _PaymentEngineShareView extends StatelessWidget {
  const _PaymentEngineShareView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PaymentEngineBloc, PaymentEngineState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        if (state.effect == PaymentEngineEffect.cancelled) {
          Navigator.of(context).pop();
        }
        if (state.effect == PaymentEngineEffect.failed &&
            state.errorMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
      },
      builder: (context, state) {
        final request = state.request;
        if (request == null) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        final qr = request.sharePayload;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Compartir cobro'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Listo', style: TextStyle(color: scheme.primary)),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              CiervoCard(
                child: Column(
                  children: [
                    Text(
                      request.counterpartyName,
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      request.concept?.trim().isNotEmpty == true
                          ? request.concept!
                          : 'Solicitud de pago',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      DisplayFormatters.formatMoney(
                        request.displayAmount,
                        currency: request.currency,
                      ),
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (qr.isNotEmpty)
                      CiervoQrView(data: qr, size: 220, brandEyes: true),
                    if (request.pinCode != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'PIN ${request.pinCode}',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(
                        'Compártelo solo con quien debe pagar.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (request.payUrl != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      SelectableText(
                        request.payUrl!,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              CiervoButton(
                label: 'Copiar y compartir',
                icon: Icons.ios_share_outlined,
                onPressed: () => _share(context, request),
              ),
              const SizedBox(height: AppSpacing.sm),
              CiervoButton(
                label: 'Copiar link',
                icon: Icons.link,
                variant: CiervoButtonVariant.secondary,
                onPressed: () => _copy(context, request.payUrl ?? qr),
              ),
              const SizedBox(height: AppSpacing.sm),
              CiervoButton(
                label: 'Escribir en NFC',
                icon: Icons.nfc,
                variant: CiervoButtonVariant.secondary,
                onPressed: () => _writeNfc(context, request),
              ),
              const SizedBox(height: AppSpacing.sm),
              CiervoButton(
                label: 'Cancelar cobro',
                icon: Icons.close,
                variant: CiervoButtonVariant.danger,
                onPressed: request.isCancellable && !state.busy
                    ? () => context.read<PaymentEngineBloc>().add(
                        PaymentEngineCancelRequested(request.id),
                      )
                    : null,
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _share(BuildContext context, PaymentEngineRequest request) async {
    final text = [
      'Ciervo te solicita un pago',
      DisplayFormatters.formatMoney(
        request.displayAmount,
        currency: request.currency,
      ),
      if (request.concept != null) request.concept,
      request.payUrl ?? request.sharePayload,
      if (request.pinCode != null) 'PIN: ${request.pinCode}',
    ].whereType<String>().join('\n');
    await SharePlus.instance.share(ShareParams(text: text));
  }

  Future<void> _copy(BuildContext context, String value) async {
    if (value.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Copiado.')));
  }

  Future<void> _writeNfc(
    BuildContext context,
    PaymentEngineRequest request,
  ) async {
    final payload = request.payUrl ?? request.sharePayload;
    if (payload.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Acerca el teléfono a la etiqueta NFC.')),
    );
    final ok = await PaymentEngineNfc.writePayload(payload);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'NFC escrito.' : 'No se pudo escribir el NFC.'),
      ),
    );
  }
}
