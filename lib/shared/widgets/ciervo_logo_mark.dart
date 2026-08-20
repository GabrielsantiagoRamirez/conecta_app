import 'package:flutter/material.dart';

import '../../features/wallet/presentation/widgets/ciervo_digital_card.dart';

/// Marca dorada CIERVO reutilizable (QR, servicios, acciones).
class CiervoLogoMark extends StatelessWidget {
  const CiervoLogoMark({
    this.size = 40,
    this.fallbackIconSize,
    this.contrastBackground = false,
    super.key,
  });

  final double size;
  final double? fallbackIconSize;

  /// Fondo claro para que el ciervo dorado se lea sobre oro o negro.
  final bool contrastBackground;

  /// Solo la cabeza del ciervo (legible en tamaños pequeños).
  static const assetPath = 'assets/branding/ciervo_head_gold.png';
  static const fullLogoPath = 'assets/notifications/ciervo_logo_gold.png';

  @override
  Widget build(BuildContext context) {
    final mark = Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Image.asset(
        fullLogoPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Icon(
          Icons.pets,
          color: CiervoBrandColors.gold,
          size: fallbackIconSize ?? size * 0.85,
        ),
      ),
    );
    if (!contrastBackground) return mark;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFFF5EEDC),
        shape: BoxShape.circle,
      ),
      child: Padding(padding: EdgeInsets.all(size * 0.12), child: mark),
    );
  }
}
