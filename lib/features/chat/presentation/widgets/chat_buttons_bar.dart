import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/chat_button.dart';
import 'chat_button_handler.dart';

class ChatButtonsBar extends StatelessWidget {
  const ChatButtonsBar({
    required this.buttons,
    required this.conversationId,
    this.enabled = true,
    this.businessId,
    this.businessName,
    this.familyKidMode = false,
    this.familyThread = false,
    this.onActionCompleted,
    super.key,
  });

  final List<ChatButton> buttons;
  final String conversationId;
  final bool enabled;
  final int? businessId;
  final String? businessName;
  final bool familyKidMode;
  final bool familyThread;
  final Future<void> Function()? onActionCompleted;

  @override
  Widget build(BuildContext context) {
    final visible = buttons
        .visibleOnMobile()
        .where((button) => isTransConectaChatAction(button.code))
        .toList();
    var effective = visible.isNotEmpty
        ? visible
        : (familyKidMode || familyThread
              ? _familyFallbackButtons()
              : _fallbackButtons());
    if (familyKidMode) {
      effective = effective
          .where((b) => isKidAllowedFamilyChatAction(b.code))
          .toList();
    } else if (familyThread) {
      effective = effective.where((b) {
        final code = b.code.replaceAll(RegExp(r'[\s_-]'), '').toLowerCase();
        return code == 'payforme' ||
            code == 'pagapormi' ||
            code == 'requestapproval' ||
            code == 'solicitaraprobacion' ||
            code == 'approval';
      }).toList();
    } else {
      effective = effective
          .where((b) => !isHomeDuplicateChatAction(b.code))
          .toList();
    }

    if (effective.isEmpty && (familyKidMode || familyThread)) {
      effective = _familyFallbackButtons();
      if (familyKidMode) {
        effective = effective
            .where((b) => isKidAllowedFamilyChatAction(b.code))
            .toList();
      } else {
        effective = effective.where((b) {
          final code = b.code.replaceAll(RegExp(r'[\s_-]'), '').toLowerCase();
          return code == 'requestapproval' ||
              code == 'solicitaraprobacion' ||
              code == 'approval';
        }).toList();
      }
    }

    if (effective.isEmpty) {
      return const SizedBox.shrink();
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Row(
        children: [
          for (final button in effective) ...[
            ActionChip(
              avatar: Icon(iconForChatButton(button.code), size: 18),
              label: Text(button.label),
              onPressed: !enabled
                  ? null
                  : () async {
                      await handleChatButtonTap(
                        context,
                        button: button,
                        conversationId: conversationId,
                        businessId: businessId,
                        businessName: businessName,
                        familyKidMode: familyKidMode,
                        familyThread: familyThread,
                      );
                      await onActionCompleted?.call();
                    },
              backgroundColor: button.visibility.isEnabled
                  ? null
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }

  List<ChatButton> _familyFallbackButtons() => const [
    ChatButton(
      code: 'payforme',
      label: 'Solicitar pago',
      visibility: ChatButtonVisibility.productionReady,
    ),
    ChatButton(
      code: 'qr',
      label: 'Comercio QR',
      visibility: ChatButtonVisibility.productionReady,
    ),
    ChatButton(
      code: 'requestapproval',
      label: 'Autorizar',
      visibility: ChatButtonVisibility.productionReady,
    ),
  ];

  List<ChatButton> _fallbackButtons() => const [
    ChatButton(
      code: 'pay',
      label: 'Pagar',
      visibility: ChatButtonVisibility.productionReady,
    ),
  ];
}
