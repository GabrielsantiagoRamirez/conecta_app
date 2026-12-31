import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/trans_conecta_scope.dart';
import '../../payment_engine/presentation/pages/payment_engine_confirm_page.dart';
import '../../marketplace/presentation/pages/marketplace_store_page.dart';
import '../presentation/bloc/qr_hub_bloc.dart';
import 'pages/qr_merchant_pay_page.dart';
import 'pages/qr_scan_preview_page.dart';
import 'pages/qr_user_action_page.dart';

/// Navega el resultado que ya resolvió [QrHubBloc].
class QrScanRouter {
  const QrScanRouter._();

  static Future<void> handle(
    BuildContext context,
    String raw, {
    String? chatConversationId,
  }) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !context.mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    final navigation = await context
        .read<QrHubBloc>()
        .runFor<QrScanNavigation?>(QrHubScanRequested(trimmed));
    if (context.mounted) Navigator.of(context).pop();
    if (!context.mounted || navigation == null) return;
    await _open(context, navigation, chatConversationId);
  }

  static Future<void> _open(
    BuildContext context,
    QrScanNavigation navigation,
    String? chatConversationId,
  ) async {
    switch (navigation) {
      case QrScanOpenPaymentEngine(:final request):
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentEngineConfirmPage(request: request),
          ),
        );
      case QrScanOpenMerchant(:final token):
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => QrMerchantPayPage(token: token),
          ),
        );
      case QrScanOpenUser(:final user):
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => QrUserActionPage(
              ciervoUserCode: user.ciervoUserCode,
              displayName: user.displayName,
              userId: user.userId,
              chatConversationId: chatConversationId,
            ),
          ),
        );
      case QrScanOpenPreview(:final preview, :final raw):
        if (TransConectaScope.hidesNotification(preview.type)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Este tipo de QR no está habilitado.'),
            ),
          );
          return;
        }
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => QrScanPreviewPage(preview: preview, rawToken: raw),
          ),
        );
      case QrScanOpenBooking(:final booking):
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Reserva encontrada'),
            content: Text(
              '${booking.businessName ?? 'Negocio'}\n'
              'Codigo: ${booking.publicCode}\n'
              'Estado: ${booking.status}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cerrar'),
              ),
            ],
          ),
        );
      case QrScanOpenStore(:final storeId):
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => MarketplaceStorePage(storeId: storeId),
          ),
        );
      case QrScanShowMessage(:final message):
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
    }
  }
}
