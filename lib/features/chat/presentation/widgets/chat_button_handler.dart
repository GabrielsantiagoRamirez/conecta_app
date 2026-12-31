import 'package:flutter/material.dart';

import '../../../delivery/presentation/pages/customer_orders_page.dart';
import '../../../memberships/presentation/pages/membership_page.dart';
import '../../../../shared/lookup/business_lookup_hit.dart';
import '../../../../shared/lookup/business_lookup_page.dart';
import '../../../kid_pay_for_me/presentation/pages/kid_pay_for_me_request_page.dart';
import '../../../kids/presentation/pages/guardian_pay_for_me_page.dart';
import '../../../qr_hub/presentation/pages/qr_hub_page.dart';
import '../../../transport/presentation/pages/transport_page.dart';
import '../../../chat_payments/presentation/pages/chat_gift_page.dart';
import '../../../chat_payments/presentation/pages/chat_pay_page.dart';
import '../../../wallet/presentation/pages/payment_approval_request_page.dart';
import '../../../wallet/presentation/pages/recharge_by_ciervo_id_page.dart';
import '../../../wallet/presentation/pages/request_money_page.dart';
import '../../../wallet/presentation/pages/wallet_page.dart';
import '../../../wallet/presentation/utils/nfc_navigation.dart';
import '../../domain/entities/chat_button.dart';

IconData iconForChatButton(String code) {
  final normalized = code.replaceAll(RegExp(r'[\s_-]'), '').toLowerCase();
  return switch (normalized) {
    'pay' || 'pagar' => Icons.send_outlined,
    'sendgift' || 'gift' || 'enviarregalo' => Icons.card_giftcard_outlined,
    'payforme' || 'pagapormi' => Icons.request_page_outlined,
    'requestapproval' ||
    'solicitaraprobacion' ||
    'approval' => Icons.verified_user_outlined,
    'rechargeaccount' ||
    'recargarcuenta' ||
    'recharge' ||
    'recargar' ||
    'rechargeid' => Icons.add_card_outlined,
    'memberships' ||
    'membresias' ||
    'membership' => Icons.workspace_premium_outlined,
    'trips' || 'viajes' => Icons.flight_outlined,
    'transport' || 'transporte' => Icons.directions_bus_outlined,
    'delivery' || 'domicilios' => Icons.delivery_dining_outlined,
    'qr' => Icons.qr_code_2_outlined,
    'nfc' || 'paynfc' || 'pagonfc' => Icons.nfc,
    _ => Icons.touch_app_outlined,
  };
}

bool isKidAllowedFamilyChatAction(String code) {
  final normalized = code.replaceAll(RegExp(r'[\s_-]'), '').toLowerCase();
  return normalized == 'payforme' ||
      normalized == 'pagapormi' ||
      normalized == 'qr' ||
      normalized == 'requestapproval' ||
      normalized == 'solicitaraprobacion' ||
      normalized == 'approval';
}

/// Acciones que ya están en Servicios CIERVO (Home) y no deben repetirse en chat.
bool isHomeDuplicateChatAction(String code) {
  final normalized = code.replaceAll(RegExp(r'[\s_-]'), '').toLowerCase();
  const duplicates = {
    'sendgift',
    'gift',
    'enviarregalo',
    'payforme',
    'pagapormi',
    'requestapproval',
    'solicitaraprobacion',
    'approval',
    'delivery',
    'domicilios',
    'qr',
    'nfc',
    'paynfc',
    'pagonfc',
    'wallet',
    'miwallet',
    'trips',
    'viajes',
    'transport',
    'transporte',
    'move',
    'tickets',
    'reservas',
    'reservations',
    'vacu',
    'vaku',
    'vakupli',
    'pin',
    'pagaporpin',
  };
  return duplicates.contains(normalized);
}

bool isTransConectaChatAction(String code) {
  final normalized = code.replaceAll(RegExp(r'[\s_-]'), '').toLowerCase();
  return !const {
    'vaku',
    'vakupli',
    'nfc',
    'paynfc',
    'pagonfc',
    'memberships',
    'membresias',
    'membership',
    'trips',
    'viajes',
    'transport',
    'transporte',
    'pin',
    'pagaporpin',
    'requestapproval',
    'solicitaraprobacion',
    'approval',
    'rechargeid',
  }.contains(normalized);
}

Future<void> handleChatButtonTap(
  BuildContext context, {
  required ChatButton button,
  required String conversationId,
  int? businessId,
  String? businessName,
  String? initialTargetCiervoCode,
  String? initialTargetUserId,
  bool familyKidMode = false,
  bool familyThread = false,
}) async {
  if (!isTransConectaChatAction(button.code)) return;
  if (!button.visibility.isEnabled) {
    final message = button.message?.trim();
    if (message != null && message.isNotEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
    return;
  }

  final code = button.code.replaceAll(RegExp(r'[\s_-]'), '').toLowerCase();
  if (familyKidMode && !isKidAllowedFamilyChatAction(code)) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Esta acción no está disponible en tu cuenta Kids.'),
      ),
    );
    return;
  }
  switch (code) {
    case 'pay':
    case 'pagar':
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatPayPage(
            chatConversationId: conversationId,
            businessId: businessId,
            businessName: businessName,
            initialTargetCiervoCode: initialTargetCiervoCode,
            initialTargetUserId: initialTargetUserId,
          ),
        ),
      );
      return;
    case 'sendgift':
    case 'gift':
    case 'enviarregalo':
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatGiftPage(
            conversationId: conversationId,
            initialTargetCiervoCode: initialTargetCiervoCode,
            initialTargetUserId: initialTargetUserId,
          ),
        ),
      );
      return;
    case 'payforme':
    case 'pagapormi':
      if (familyKidMode) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => KidPayForMeRequestPage(
              businessId: businessId?.toString(),
              businessName: businessName,
            ),
          ),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RequestMoneyPage(
            chatConversationId: conversationId,
            businessId: businessId,
            initialPayerCiervoCode: initialTargetCiervoCode,
            payerOptional: familyKidMode,
          ),
        ),
      );
      return;
    case 'requestapproval':
    case 'solicitaraprobacion':
    case 'approval':
      if (familyKidMode) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const KidPayForMeRequestPage(),
          ),
        );
        return;
      }
      if (familyThread) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const GuardianPayForMePage()),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PaymentApprovalRequestPage(
            chatConversationId: conversationId,
            businessId: businessId,
          ),
        ),
      );
      return;
    case 'qr':
      if (familyKidMode) {
        final picked = await Navigator.of(context).push<BusinessLookupHit>(
          MaterialPageRoute(builder: (_) => const BusinessLookupPage()),
        );
        if (!context.mounted || picked == null) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => KidPayForMeRequestPage(
              businessId: picked.id,
              businessName: picked.name,
            ),
          ),
        );
        return;
      }
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const QrHubPage()));
      return;
    case 'rechargeaccount':
    case 'recargarcuenta':
    case 'recharge':
    case 'recargar':
    case 'rechargeid':
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RechargeByCiervoIdPage(
            initialCiervoCode: initialTargetCiervoCode,
          ),
        ),
      );
      return;
    case 'delivery':
    case 'domicilios':
      if (businessId != null) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CustomerOrdersPage()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Abre un chat con un negocio para pedir domicilio.'),
          ),
        );
      }
      return;
    case 'memberships':
    case 'membresias':
    case 'membership':
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const MembershipPage()));
      return;
    case 'trips':
    case 'viajes':
    case 'transport':
    case 'transporte':
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const TransportPage()));
      return;
    case 'wallet':
    case 'miwallet':
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const WalletPage()));
      return;
    case 'nfc':
    case 'paynfc':
    case 'pagonfc':
      await openNfcPaySetup(
        context,
        businessId: businessId,
        businessName: businessName,
      );
      return;
    default:
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Accion ${button.label} no disponible aun.')),
      );
  }
}

Future<void> showChatButtonsSheet(
  BuildContext context, {
  required List<ChatButton> buttons,
  required String conversationId,
  int? businessId,
  String? businessName,
}) async {
  final visible = buttons
      .visibleOnMobile()
      .where(
        (b) =>
            isTransConectaChatAction(b.code) &&
            !isHomeDuplicateChatAction(b.code),
      )
      .toList();
  if (visible.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No hay acciones disponibles en este chat.'),
      ),
    );
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        children: [
          for (final button in visible)
            ListTile(
              leading: Icon(iconForChatButton(button.code)),
              title: Text(button.label),
              subtitle: !button.visibility.isEnabled && button.message != null
                  ? Text(button.message!)
                  : null,
              onTap: () async {
                Navigator.pop(sheetContext);
                await handleChatButtonTap(
                  context,
                  button: button,
                  conversationId: conversationId,
                  businessId: businessId,
                  businessName: businessName,
                );
              },
            ),
        ],
      ),
    ),
  );
}
