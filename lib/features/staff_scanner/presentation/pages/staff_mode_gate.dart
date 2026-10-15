import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/experience/experience_mode_bloc.dart';
import '../../../../shared/widgets/ciervo_bottom_nav_scaffold.dart';
import '../../../../shared/widgets/ciervo_brand_loader.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../experience/presentation/pages/experience_mode_page.dart';
import '../../data/staff_scanner_repository.dart';
import '../bloc/staff_scanner_bloc.dart';
import 'staff_scanner_home_page.dart';

class StaffModeGate extends StatelessWidget {
  const StaffModeGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StaffScannerBloc(
        getIt<StaffScannerRepository>(),
        getIt<AuthRepository>(),
      )..add(const StaffScannerPermissionsStarted()),
      child: const _StaffModeGateView(),
    );
  }
}

class _StaffModeGateView extends StatelessWidget {
  const _StaffModeGateView();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StaffScannerBloc>().state;
    if (state.permissions == null &&
        (state.status == StaffScannerStatus.initial ||
            state.status == StaffScannerStatus.loading)) {
      return const Scaffold(
        body: CiervoBrandLoader(message: 'Validando permisos del personal'),
      );
    }

    final permissions = state.permissions;
    if (permissions == null || !permissions.isStaff) {
      if (!context.watch<ExperienceModeBloc>().state.hasSelection) {
        return const ExperienceModePage();
      }
      return const CiervoBottomNavScaffold();
    }
    if (!permissions.canScan) {
      return const _StaffBlockedPage();
    }
    return StaffScannerHomePage(permissions: permissions);
  }
}

class _StaffBlockedPage extends StatelessWidget {
  const _StaffBlockedPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Modo personal'),
      actions: [
        IconButton(
          tooltip: 'Cerrar sesion',
          onPressed: () => context.read<StaffScannerBloc>().add(
            const StaffScannerLogout(),
          ),
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: CiervoErrorState(
        title: 'Sin permisos moviles',
        description:
            'Tu cuenta de personal no tiene permisos moviles asignados. Pide al dueno del negocio habilitar el lector QR.',
      ),
    ),
  );
}
