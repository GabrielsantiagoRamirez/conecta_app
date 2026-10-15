import 'package:flutter/material.dart';

import '../../features/vakupli/presentation/bloc/vaku_extra_slots_ack_bloc.dart';

/// Modal obligatorio antes de mejorar membresía si hay cupos extra Vaku activos.
///
/// Retorna `true` si el usuario confirma continuar el upgrade,
/// `false` si cancela o si no hace falta acknowledge.
Future<bool> acknowledgeVakuExtraSlotsBeforeUpgrade(
  BuildContext context,
) async {
  final bloc = VakuExtraSlotsAckBloc.create()
    ..add(const VakuExtraSlotsAckLoad());
  final ready = await bloc.stream.firstWhere((state) => state.ready);
  await bloc.close();
  if (!context.mounted) return false;
  if (ready.failed || ready.status == null) return true;
  final status = ready.status!;
  if (!status.acknowledgeBeforePlanUpgrade) return true;
  final modal = status.upgradeModal;
  final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: Text(modal.title),
            content: SingleChildScrollView(child: Text(modal.body)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(modal.cancelLabel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(modal.continueUpgradeLabel),
              ),
            ],
          ),
        ),
      );
  return confirmed == true;
}
