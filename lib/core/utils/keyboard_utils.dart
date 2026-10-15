import 'package:flutter/material.dart';

/// Oculta el teclado sin afectar la navegación ni otros gestos.
void dismissKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

/// Envuelve la app para cerrar el teclado al tocar fuera de un campo de texto.
///
/// Escribir en un [TextField] no dispara el cierre; solo interacciones fuera
/// del campo (toque en fondo, scroll, botones, cambio de pestaña, etc.).
class DismissKeyboardScope extends StatelessWidget {
  const DismissKeyboardScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _dismissIfTapIsOutsideField,
      behavior: HitTestBehavior.translucent,
      child: child,
    );
  }
}

void _dismissIfTapIsOutsideField() {
  final focused = FocusManager.instance.primaryFocus;
  if (focused == null || !focused.hasFocus) return;
  final ctx = focused.context;
  if (ctx is Element && _elementTreeHasEditable(ctx)) return;
  focused.unfocus();
}

bool _elementTreeHasEditable(Element root) {
  if (root.widget is EditableText) return true;
  var found = false;
  root.visitChildren((child) {
    if (found) return;
    if (_elementTreeHasEditable(child)) found = true;
  });
  return found;
}
