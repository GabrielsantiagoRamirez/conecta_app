import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../core/utils/pay_for_me_labels.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../bloc/kid_payment_request_bloc.dart';

class KidPaymentRequestWaitingPage extends StatelessWidget {
  const KidPaymentRequestWaitingPage({required this.requestId, super.key});

  final int requestId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidPaymentRequestBloc(getIt<KidsRepository>())
        ..add(KidPaymentRequestStarted(requestId)),
      child: const _KidPaymentRequestWaitingView(),
    );
  }
}

class _KidPaymentRequestWaitingView extends StatefulWidget {
  const _KidPaymentRequestWaitingView();

  @override
  State<_KidPaymentRequestWaitingView> createState() =>
      _KidPaymentRequestWaitingViewState();
}

class _KidPaymentRequestWaitingViewState
    extends State<_KidPaymentRequestWaitingView> {
  Timer? _tick;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidPaymentRequestBloc, KidPaymentRequestState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        if (state.status == KidPaymentRequestStatus.cancelled) {
          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        final request = state.request;
        final loading = state.status == KidPaymentRequestStatus.loading ||
            state.status == KidPaymentRequestStatus.initial;
        final error = state.errorMessage;
        final cancelling = state.cancelling;
        return Scaffold(
      appBar: AppBar(title: const Text('Solicitud enviada')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          if (loading && request == null)
            const LinearProgressIndicator()
          else if (request != null) ...[
            CiervoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    request.merchantName?.trim().isNotEmpty == true
                        ? request.merchantName!
                        : 'Comercio',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    DisplayFormatters.formatMoney(
                      request.amount,
                      currency: request.currency,
                    ),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (request.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(request.description!),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    PayForMeLabels.statusLabel(
                      request.statusLabel.isNotEmpty
                          ? request.statusLabel
                          : request.statusKey,
                    ),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(_bodyFor(request)),
                  if (request.isApproved) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _countdown(request),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (_qrData(request) != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Center(
                        child: QrImageView(data: _qrData(request)!, size: 180),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const Text(
                        'El comercio escanea este QR. El PIN completo lo tiene tu tutor.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ],
              ),
            ),
            if (request.isPendingParent) ...[
              const SizedBox(height: AppSpacing.lg),
              CiervoButton(
                label: cancelling ? 'Cancelando' : 'Cancelar solicitud',
                icon: Icons.close,
                variant: CiervoButtonVariant.secondary,
                onPressed: cancelling
                    ? null
                    : () => context.read<KidPaymentRequestBloc>().add(
                        const KidPaymentRequestCancel(),
                      ),
              ),
            ],
          ],
          if (error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    );
      },
    );
  }

  String _bodyFor(PaymentRequest request) {
    if (request.isPendingParent) {
      return 'Esperando autorización de tu administrador. El comercio aún no puede cobrar.';
    }
    if (request.isApproved) {
      return 'Tu tutor autorizó el pago. El comercio cobra con PIN o QR durante 3 minutos. El PIN se muestra una sola vez a tu tutor.';
    }
    if (request.isRejected) {
      return 'Solicitud rechazada. No autorizada por el administrador.';
    }
    if (request.statusKey.contains('PAID')) {
      return 'Pago confirmado.';
    }
    if (request.statusKey.contains('EXPIR')) {
      return 'La autorización expiró. Solicita una nueva.';
    }
    return PayForMeLabels.statusLabel(request.statusKey);
  }

  String? _qrData(PaymentRequest request) {
    final payload = request.authorization?.qrPayload?.trim();
    if (payload != null && payload.isNotEmpty) return payload;
    return null;
  }

  String _countdown(PaymentRequest request) {
    final expires = request.authorization?.expiresAt?.toLocal();
    if (expires == null) {
      return 'Autorizado. El comercio tiene 3 minutos para cobrar.';
    }
    final left = expires.difference(_now);
    if (left.isNegative) return 'La autorización expiró. Solicita una nueva.';
    final m = left.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = left.inSeconds.remainder(60).toString().padLeft(2, '0');
    return 'Vigencia $m:$s';
  }
}
