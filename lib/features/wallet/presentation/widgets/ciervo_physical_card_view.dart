import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_logo_mark.dart';
import '../../domain/entities/nfc_models.dart';
import 'ciervo_digital_card.dart';

class CiervoPhysicalCardView extends StatelessWidget {
  const CiervoPhysicalCardView({required this.card, super.key});

  final PhysicalNfcCard card;

  @override
  Widget build(BuildContext context) {
    final blocked = card.isBlocked || card.isRevoked;
    final colors = _paletteFor(card.purpose, blocked);

    return AspectRatio(
      aspectRatio: 1.586,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadii.card,
          boxShadow: [
            BoxShadow(
              color: colors.glow.withValues(alpha: blocked ? 0.06 : 0.22),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: AppRadii.card,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: colors.gradient,
                  ),
                ),
              ),
              const CustomPaint(painter: _CardSheenPainter()),
              Positioned(
                right: -28,
                top: -36,
                child: IgnorePointer(
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          CiervoBrandColors.gold.withValues(alpha: 0.16),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const CiervoLogoMark(size: 34, contrastBackground: true),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Trans Conecta',
                                style: TextStyle(
                                  color: CiervoBrandColors.gold.withValues(
                                    alpha: 0.95,
                                  ),
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2.4,
                                  fontSize: 12,
                                  height: 1,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'TARJETA FÍSICA NFC',
                                style: TextStyle(
                                  color: CiervoBrandColors.goldSoft.withValues(
                                    alpha: 0.75,
                                  ),
                                  fontSize: 8,
                                  letterSpacing: 1.15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.contactless,
                          color: CiervoBrandColors.gold.withValues(alpha: 0.95),
                          size: 30,
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const _EmvChip(),
                        const SizedBox(width: AppSpacing.sm),
                        Icon(
                          _purposeIcon(card.purpose),
                          size: 18,
                          color: CiervoBrandColors.goldSoft.withValues(
                            alpha: 0.85,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      card.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFF7F1E4),
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        letterSpacing: 0.6,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _groupedUid(card.maskedUid),
                      style: TextStyle(
                        color: CiervoBrandColors.gold.withValues(alpha: 0.95),
                        letterSpacing: 2.2,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        _MetaChip(label: card.purposeLabel.toUpperCase()),
                        if (card.identifier != null &&
                            card.identifier!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              card.identifier!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFB7B1A6),
                                fontSize: 11,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ] else
                          const Spacer(),
                        _StatusDot(
                          label: _statusLabel(card),
                          color: blocked
                              ? CiervoBrandColors.expense
                              : CiervoBrandColors.income,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (blocked)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.38),
                    ),
                    child: Align(
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC1A0E0E),
                          borderRadius: AppRadii.control,
                          border: Border.all(
                            color: CiervoBrandColors.expense.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                        child: Text(
                          card.isRevoked ? 'REVOCADA' : 'BLOQUEADA',
                          style: const TextStyle(
                            color: Color(0xFFFFC9C9),
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: AppRadii.card,
                      border: Border.all(
                        color: CiervoBrandColors.gold.withValues(
                          alpha: blocked ? 0.28 : 0.55,
                        ),
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _purposeIcon(PhysicalNfcPurpose purpose) {
    return switch (purpose) {
      PhysicalNfcPurpose.pass => Icons.wallet_outlined,
      PhysicalNfcPurpose.kids => Icons.child_care_outlined,
      PhysicalNfcPurpose.move => Icons.directions_car_outlined,
    };
  }

  static String _statusLabel(PhysicalNfcCard card) {
    if (card.isRevoked) return 'Revocada';
    if (card.isBlocked) return 'Bloqueada';
    return 'Activa';
  }

  static String _groupedUid(String masked) {
    return masked.replaceAll('…', '  ·  ').replaceAll('...', '  ·  ');
  }

  static _CardPalette _paletteFor(PhysicalNfcPurpose purpose, bool blocked) {
    if (blocked) {
      return const _CardPalette(
        gradient: [Color(0xFF2A2A2A), Color(0xFF141414), Color(0xFF1C1C1C)],
        glow: Color(0xFF000000),
      );
    }
    return switch (purpose) {
      PhysicalNfcPurpose.move => const _CardPalette(
        gradient: [Color(0xFF1A241C), Color(0xFF0C100E), Color(0xFF16140C)],
        glow: Color(0xFFB88932),
      ),
      PhysicalNfcPurpose.kids => const _CardPalette(
        gradient: [Color(0xFF2C2218), Color(0xFF100C08), Color(0xFF1E160E)],
        glow: Color(0xFFD4AF37),
      ),
      PhysicalNfcPurpose.pass => const _CardPalette(
        gradient: [Color(0xFF2A2418), Color(0xFF0C0A08), Color(0xFF1A140C)],
        glow: Color(0xFFD4AF37),
      ),
    };
  }
}

class _CardPalette {
  const _CardPalette({required this.gradient, required this.glow});

  final List<Color> gradient;
  final Color glow;
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: AppRadii.control,
        color: CiervoBrandColors.gold.withValues(alpha: 0.12),
        border: Border.all(
          color: CiervoBrandColors.gold.withValues(alpha: 0.55),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: CiervoBrandColors.gold,
          fontSize: 10,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 6),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _EmvChip extends StatelessWidget {
  const _EmvChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 36,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF4DE9A), Color(0xFFC49A3C), Color(0xFF8A6418)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(color: const Color(0xFFE8C56A), width: 0.8),
      ),
      child: const CustomPaint(painter: _ChipContactsPainter()),
    );
  }
}

class _ChipContactsPainter extends CustomPainter {
  const _ChipContactsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xFF6B4E12).withValues(alpha: 0.55)
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;
    final inset = 5.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          inset,
          inset,
          size.width - inset * 2,
          size.height - inset * 2,
        ),
        const Radius.circular(3),
      ),
      line,
    );
    canvas.drawLine(
      Offset(size.width / 2, inset),
      Offset(size.width / 2, size.height - inset),
      line,
    );
    canvas.drawLine(
      Offset(inset, size.height / 2),
      Offset(size.width - inset, size.height / 2),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CardSheenPainter extends CustomPainter {
  const _CardSheenPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final wave = Paint()
      ..color = CiervoBrandColors.gold.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var i = 0; i < 5; i++) {
      final path = Path();
      final y = size.height * (0.28 + i * 0.11);
      path.moveTo(0, y);
      path.quadraticBezierTo(size.width * 0.48, y + 16, size.width, y - 8);
      canvas.drawPath(path, wave);
    }

    final sheen = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.white.withValues(alpha: 0.10),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width * 0.42, 0)
        ..lineTo(0, size.height * 0.72)
        ..close(),
      sheen,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
