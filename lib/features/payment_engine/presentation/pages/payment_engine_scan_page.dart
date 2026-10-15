import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/raw_qr_scanner_page.dart';
import '../../data/payment_engine_repository.dart';
import '../../domain/payment_engine_models.dart';
import '../bloc/payment_engine_bloc.dart';
import 'payment_engine_confirm_page.dart';

class PaymentEngineScanPage extends StatelessWidget {
  const PaymentEngineScanPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentEngineBloc(getIt<PaymentEngineRepository>()),
      child: const _PaymentEngineScanView(),
    );
  }
}

class _PaymentEngineScanView extends StatefulWidget {
  const _PaymentEngineScanView();

  @override
  State<_PaymentEngineScanView> createState() => _PaymentEngineScanViewState();
}

class _PaymentEngineScanViewState extends State<_PaymentEngineScanView> {
  final _manual = TextEditingController();

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PaymentEngineBloc, PaymentEngineState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        if (state.effect == PaymentEngineEffect.failed &&
            state.errorMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
        final request = state.request;
        if (state.effect == PaymentEngineEffect.resolved && request != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PaymentEngineConfirmPage(request: request),
            ),
          );
        }
      },
      builder: (context, state) {
        final busy = state.busy;
        return Scaffold(
          appBar: AppBar(title: const Text('Pagar con QR o PIN')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              CiervoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Escanea el QR Ciervo, ingresa el PIN de 6 dígitos o el código del comercio.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    CiervoButton(
                      label: 'Escanear QR',
                      icon: Icons.qr_code_scanner,
                      onPressed: busy ? null : _scan,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _manual,
                      decoration: const InputDecoration(
                        labelText: 'PIN, token o Merchant ID',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoButton(
                      label: busy ? 'Buscando…' : 'Continuar',
                      icon: Icons.arrow_forward,
                      variant: CiervoButtonVariant.secondary,
                      onPressed: busy ? null : () => _resolve(_manual.text),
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

  Future<void> _scan() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const RawQrScannerPage()),
    );
    if (raw == null || raw.isEmpty || !mounted) return;
    await _resolve(raw);
  }

  Future<void> _resolve(String raw) async {
    final value = raw.trim();
    if (value.isEmpty) return;
    final token = PaymentEngineToken.fromRaw(value);
    await context.read<PaymentEngineBloc>().run(
      PaymentEngineResolveRequested(
        token: token,
        payload: value,
        pin: PaymentEngineToken.looksLikePin(value) ? value : null,
      ),
    );
  }
}
