import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Símbolo de Trans Conecta dentro de un marco circular.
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

  static const assetPath = 'assets/icon/trans_conecta.png';
  static const fullLogoPath = 'assets/branding/trans_conecta.jpg';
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
          Icons.diversity_3,
          color: AppColors.primary,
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
            color: AppColors.primary.withValues(alpha: 0.85),
            width: size >= 40 ? 1.4 : 1,
          ),
        ),
        child: ClipOval(child: mark),
      ),
    );
  }
}
