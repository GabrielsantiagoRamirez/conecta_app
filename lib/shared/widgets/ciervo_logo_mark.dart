import 'package:flutter/material.dart';

import '../../features/wallet/presentation/widgets/ciervo_digital_card.dart';

/// Marca dorada CIERVO. El PNG trae fondo negro: se recorta en círculo
/// oscuro con aro oro para que se lea en modo claro y oscuro.
class CiervoLogoMark extends StatelessWidget {
  const CiervoLogoMark({
    this.size = 40,
    this.fallbackIconSize,
    this.contrastBackground = false,
    super.key,
  });

  final double size;
  final double? fallbackIconSize;

  /// Conservado por compatibilidad. El badge oscuro se usa siempre.
  final bool contrastBackground;

  static const assetPath = 'assets/branding/ciervo_head_gold.png';
  static const fullLogoPath = 'assets/notifications/ciervo_logo_gold.png';
  static const _disc = Color(0xFF0B0B0B);

  @override
  Widget build(BuildContext context) {
    final mark = Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Image.asset(
        fullLogoPath,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(
          Icons.pets,
          color: CiervoBrandColors.gold,
          size: fallbackIconSize ?? size * 0.7,
        ),
      ),
    );

    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _disc,
          shape: BoxShape.circle,
          border: Border.all(
            color: CiervoBrandColors.gold.withValues(alpha: 0.85),
            width: size >= 40 ? 1.4 : 1,
          ),
        ),
        child: ClipOval(child: mark),
      ),
    );
  }
}
