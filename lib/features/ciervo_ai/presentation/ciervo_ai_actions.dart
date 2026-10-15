import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../delivery/presentation/pages/customer_orders_page.dart';
import '../../reservations/presentation/pages/reservations_page.dart';
import '../../wallet/presentation/pages/wallet_page.dart';

/// La IA nunca cobra ni reserva: estos botones abren pantallas Ciervo reales.
void openCiervoAiProposedAction(BuildContext context, String action) {
  final value = action.toLowerCase();
  if (value.contains('wallet') ||
      value.contains('pago') ||
      value.contains('transfer') ||
      value.contains('saldo') ||
      value.contains('recarga')) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const WalletPage()),
    );
    return;
  }
  if (value.contains('ticket') || value.contains('cine') || value.contains('evento')) {
    context.push('/tickets');
    return;
  }
  if (value.contains('market') ||
      value.contains('comercio') ||
      value.contains('tienda') ||
      value.contains('promo')) {
    context.push('/marketplace');
    return;
  }
  if (value.contains('delivery') || value.contains('domicilio')) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CustomerOrdersPage()),
    );
    return;
  }
  if (value.contains('reserva') || value.contains('restaurant')) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ReservationsPage()),
    );
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        'Confirma tú este paso en Ciervo. La IA no ejecuta: $action',
      ),
    ),
  );
}
