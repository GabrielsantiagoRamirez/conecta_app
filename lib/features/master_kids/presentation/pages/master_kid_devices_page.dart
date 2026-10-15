import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';
import '../bloc/master_kid_devices_bloc.dart';

class MasterKidDevicesPage extends StatelessWidget {
  const MasterKidDevicesPage({required this.kidId, super.key});

  final int kidId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          MasterKidDevicesBloc(getIt<MasterKidsRepository>(), kidId)
            ..add(const MasterKidDevicesStarted()),
      child: const _MasterKidDevicesView(),
    );
  }
}

class _MasterKidDevicesView extends StatelessWidget {
  const _MasterKidDevicesView();

  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<MasterKidDevicesBloc>();
    final done = bloc.stream.firstWhere((state) => !state.busy);
    bloc.add(const MasterKidDevicesStarted());
    await done;
  }

  Future<void> _register(BuildContext context) async {
    final firebaseUid = TextEditingController();
    final deviceId = TextEditingController();
    final platform = TextEditingController(text: 'android');
    final appVersion = TextEditingController();
    final command = await showDialog<RegisterKidDeviceCommand>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Registrar dispositivo Kids'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: firebaseUid,
                decoration: const InputDecoration(labelText: 'Firebase UID'),
              ),
              TextField(
                controller: deviceId,
                decoration: const InputDecoration(
                  labelText: 'ID de instalación',
                ),
              ),
              TextField(
                controller: platform,
                decoration: const InputDecoration(labelText: 'Plataforma'),
              ),
              TextField(
                controller: appVersion,
                decoration: const InputDecoration(labelText: 'Versión app'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (firebaseUid.text.trim().isEmpty ||
                  deviceId.text.trim().isEmpty ||
                  appVersion.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(
                dialogContext,
                RegisterKidDeviceCommand(
                  firebaseUid: firebaseUid.text.trim(),
                  deviceId: deviceId.text.trim(),
                  platform: platform.text.trim(),
                  appVersion: appVersion.text.trim(),
                ),
              );
            },
            child: const Text('Registrar'),
          ),
        ],
      ),
    );
    firebaseUid.dispose();
    deviceId.dispose();
    platform.dispose();
    appVersion.dispose();
    if (command == null || !context.mounted) return;
    context.read<MasterKidDevicesBloc>().add(
      MasterKidDevicesSubmitted(MasterKidDevicesRegister(command)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MasterKidDevicesBloc, MasterKidDevicesState>(
      builder: (context, state) {
        final busy = state.busy;
        final devices = state.devices;
        final error = state.error;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Dispositivos Kids'),
            actions: [
              IconButton(
                onPressed: busy
                    ? null
                    : () => context.read<MasterKidDevicesBloc>().add(
                        const MasterKidDevicesStarted(),
                      ),
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Registrar dispositivo',
                onPressed: busy ? null : () => _register(context),
                icon: const Icon(Icons.add_to_home_screen_outlined),
              ),
            ],
          ),
          body: busy && devices == null
              ? const Center(child: CircularProgressIndicator())
              : error != null && devices == null
              ? Center(child: Text(error))
              : RefreshIndicator(
                  onRefresh: () => _refresh(context),
                  child: ListView(
                    children: [
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(error),
                        ),
                      if (devices?.isEmpty ?? true)
                        const ListTile(title: Text('No hay dispositivos')),
                      for (final device in devices ?? const [])
                        ListTile(
                          leading: Icon(
                            device.revoked
                                ? Icons.phonelink_erase
                                : device.approved
                                ? Icons.verified_user
                                : Icons.pending,
                          ),
                          title: Text(device.deviceId),
                          subtitle: Text(
                            '${device.platform ?? 'plataforma desconocida'} · '
                            '${device.revoked
                                ? 'revocado'
                                : device.approved
                                ? 'aprobado'
                                : 'pendiente'}',
                          ),
                          trailing: device.revoked
                              ? null
                              : device.approved
                              ? IconButton(
                                  tooltip: 'Revocar',
                                  onPressed: busy
                                      ? null
                                      : () => context
                                            .read<MasterKidDevicesBloc>()
                                            .add(
                                              MasterKidDevicesSubmitted(
                                                MasterKidDevicesRevoke(
                                                  device.id,
                                                ),
                                              ),
                                            ),
                                  icon: const Icon(Icons.block),
                                )
                              : IconButton(
                                  tooltip: 'Aprobar',
                                  onPressed: busy
                                      ? null
                                      : () => context
                                            .read<MasterKidDevicesBloc>()
                                            .add(
                                              MasterKidDevicesSubmitted(
                                                MasterKidDevicesApprove(
                                                  device.id,
                                                ),
                                              ),
                                            ),
                                  icon: const Icon(Icons.check),
                                ),
                        ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}
