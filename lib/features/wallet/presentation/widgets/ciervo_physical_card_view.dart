import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/nfc_models.dart';
import 'ciervo_digital_card.dart';
import '../../../../shared/widgets/ciervo_logo_mark.dart';

class CiervoPhysicalCardView extends StatelessWidget {
  const CiervoPhysicalCardView({required this.card, super.key});

  final PhysicalNfcCard card;

  @override
  Widget build(BuildContext context) {
    final blocked = card.isBlocked || card.isRevoked;
    return AspectRatio(
      aspectRatio: 1.68,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: blocked
                ? const [Color(0xFF3A3A3A), Color(0xFF1C1C1C)]
                : const [
                    Color(0xFF2A2418),
                    Color(0xFF0F0D0A),
                    Color(0xFF1A140C),
                  ],
          ),
          border: Border.all(
            color: CiervoBrandColors.gold.withValues(alpha: 0.55),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CiervoLogoMark(size: 36, contrastBackground: true),
                  const Spacer(),
                  Icon(
                    Icons.contactless,
                    color: CiervoBrandColors.gold.withValues(alpha: 0.9),
                    size: 28,
                  ),
                ],
              ),
              const Spacer(),
              Container(
                width: 42,
                height: 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE6C36A), Color(0xFFB88932)],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                card.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFF5EEDC),
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              Text(
                'UID ${card.maskedUid}',
                style: TextStyle(
                  color: CiervoBrandColors.gold.withValues(alpha: 0.9),
                  letterSpacing: 1.4,
                  fontSize: 13,
                ),
              ),
              if (card.identifier != null) ...[
                const SizedBox(height: 2),
                Text(
                  card.identifier!,
                  style: const TextStyle(
                    color: Color(0xFF9A968E),
                    fontSize: 11,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                blocked ? card.status.toUpperCase() : 'TARJETA FÍSICA NFC',
                style: TextStyle(
                  color: blocked
                      ? const Color(0xFFE25D5D)
                      : CiervoBrandColors.goldSoft,
                  fontSize: 10,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
