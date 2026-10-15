import 'package:flutter/widgets.dart';

/// Radio único de la app: **12px**.
///
/// Redondeado consistente (botones, inputs, cards, chips, sheets).
/// Lo circular queda solo para logos Ciervo y avatares.
abstract final class AppRadii {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 12;
  static const double controlPx = 12;
  static const double cardPx = 12;
  static const double lg = 12;
  static const double xl = 12;

  /// @Deprecated: no usar cápsulas; se mantiene como 12 para no romper imports.
  static const double pill = 12;

  static const BorderRadius control = BorderRadius.all(
    Radius.circular(controlPx),
  );
  static const BorderRadius card = control;
  static const BorderRadius input = control;
  static const BorderRadius chip = control;
  static const BorderRadius nav = control;

  static const BorderRadius sheetTop = BorderRadius.vertical(
    top: Radius.circular(controlPx),
  );

  static const RoundedRectangleBorder controlShape = RoundedRectangleBorder(
    borderRadius: control,
  );

  static const RoundedRectangleBorder cardShape = controlShape;
}
