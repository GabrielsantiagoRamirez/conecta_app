import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/ciervo_id_qr.dart';
import '../../core/utils/ciervo_share.dart';
import '../identity/ciervo_session_identity_bloc.dart';
import 'ciervo_qr_view.dart';
import 'ciervo_user_id_badge.dart';

Future<void> showCiervoIdQrDialog(
  BuildContext context, {
  required String ciervoUserCode,
  String? displayName,
  String? qrPayload,
}) async {
  final code = ciervoUserCode.trim().toUpperCase();
  if (code.isEmpty) return;
  final payload = qrPayload ?? CiervoIdQr.payloadForCode(code);

  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(displayName == null ? 'Mi Trans Conecta ID' : 'QR de $displayName'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CiervoQrView(data: payload, size: 200),
          const SizedBox(height: AppSpacing.md),
          SelectableText(
            code,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Pide que escaneen este codigo para pagarte o enviarte un regalo.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => copyCiervoId(context, code),
          child: const Text('Copiar ID'),
        ),
        TextButton(
          onPressed: () => CiervoShare.shareText(
            'Mi Trans Conecta ID: $code\n$payload',
            subject: 'Trans Conecta',
          ),
          child: const Text('Compartir'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}

Future<void> showMyCiervoIdQrDialog(BuildContext context) async {
  final identity = await CiervoSessionIdentityBloc.resolveWalletIdentity();
  if (!context.mounted) return;
  if (identity == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No pudimos cargar tu Trans Conecta ID.')),
    );
    return;
  }
  await showCiervoIdQrDialog(
    context,
    ciervoUserCode: identity.ciervoUserCode,
    qrPayload: identity.qrPayload,
  );
}
