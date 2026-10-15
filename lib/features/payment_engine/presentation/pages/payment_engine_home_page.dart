import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import 'payment_engine_create_page.dart';
import 'payment_engine_inbox_page.dart';
import 'payment_engine_scan_page.dart';

class PaymentEngineHomePage extends StatelessWidget {
  const PaymentEngineHomePage({this.forKids = false, super.key});

  final bool forKids;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Link de pago')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            forKids
                ? 'Pide un pago. Tu tutor autoriza desde su Ciervo.'
                : 'Cobra o paga con el mismo QR, link, PIN o NFC de Ciervo.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.lg),
          CiervoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CiervoButton(
                  label: forKids ? 'Pedir a mi tutor' : 'Solicitar / cobrar',
                  icon: Icons.request_page_outlined,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          PaymentEngineCreatePage(forKids: forKids),
                    ),
                  ),
                ),
                if (!forKids) ...[
                  const SizedBox(height: AppSpacing.sm),
                  CiervoButton(
                    label: 'Escanear o ingresar PIN',
                    icon: Icons.qr_code_scanner,
                    variant: CiervoButtonVariant.secondary,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PaymentEngineScanPage(),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                CiervoButton(
                  label: forKids ? 'Mis solicitudes' : 'Bandeja de solicitudes',
                  icon: Icons.inbox_outlined,
                  variant: CiervoButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PaymentEngineInboxPage(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
