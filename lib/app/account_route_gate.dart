import '../features/experience/presentation/pages/experience_mode_page.dart';
import '../core/experience/experience_mode_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ciervo_clud/shared/widgets/ciervo_user_id_badge.dart';
import 'package:flutter/material.dart';
// import 'package:go_router/go_router.dart';

import '../core/di/service_locator.dart';
import '../core/session/auth_token_claims.dart';
import '../core/session/session_manager.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/auth/presentation/pages/splash_page.dart';
// import '../features/kid_shell/presentation/pages/kid_shell_page.dart';
import '../features/staff_scanner/presentation/pages/staff_mode_gate.dart';
import '../shared/widgets/ciervo_bottom_nav_scaffold.dart';
// import '../features/staff_orders/presentation/pages/staff_orders_page.dart';

class AccountRouteGate extends StatefulWidget {
  const AccountRouteGate({super.key});

  @override
  State<AccountRouteGate> createState() => _AccountRouteGateState();
}

class _AccountRouteGateState extends State<AccountRouteGate> {
  late Future<AuthTokenClaims?> _claims;

  @override
  void initState() {
    super.initState();
    _claims = _loadClaims();
  }

  Future<AuthTokenClaims?> _loadClaims() async {
    final token = await getIt<SessionManager>().accessToken();
    if (token == null || token.isEmpty) return null;
    return AuthTokenClaims.fromJwt(token);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AuthTokenClaims?>(
    future: _claims,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const SplashPage(
          message: 'Trans Conecta',
          showRotatingPhrases: false,
        );
      }

      final claims = snapshot.data;
      final routeKind = claims?.routeKind ?? 'Client';

      return switch (routeKind) {
        'Staff' => const StaffModeGate(),
        // 'Kid' => const KidShellPage(), // Kids fuera del alcance de Trans Conecta.
        'Kid' => const _UnavailableAccount(),
        'BusinessOwner' => const _OperationsHome(
          title: 'Operaciones del negocio',
        ),
        'SuperAdmin' => const _OperationsHome(
          title: 'Operaciones de administración',
        ),
        _ => const _ClientEntry(),
      };
    },
  );
}

class _ClientEntry extends StatelessWidget {
  const _ClientEntry();

  @override
  Widget build(BuildContext context) {
    if (!context.watch<ExperienceModeBloc>().state.hasSelection) {
      return const ExperienceModePage();
    }

    return const CiervoUserIdOverlay(child: CiervoBottomNavScaffold());
  }
}

class _OperationsHome extends StatelessWidget {
  const _OperationsHome({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: [
        IconButton(
          tooltip: 'Cerrar sesion',
          onPressed: signOutWithAuthBloc,
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Usa el panel web con tu perfil autorizado para gestionar las operaciones del comercio.',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 20),
        // FilledButton.icon(
        // onPressed: () => context.push('/movie/consume'),
        // icon: const Icon(Icons.qr_code_scanner),
        // label: const Text('Consumir entrada QR Movie'),
        // ),
        // const SizedBox(height: 12),
        // FilledButton.icon(
        // onPressed: () => context.push('/business/kids-payment'),
        // icon: const Icon(Icons.point_of_sale_outlined),
        // label: const Text('Validar y ejecutar pago Kids'),
        // ),
        // const SizedBox(height: 12),
        // FilledButton.icon(
        // onPressed: () => context.push('/business/nfc'),
        // icon: const Icon(Icons.nfc),
        // label: const Text('Validar y cobrar con NFC'),
        // ),
        // const SizedBox(height: 12),
        // FilledButton.icon(
        // onPressed: () => context.push('/business/point'),
        // icon: const Icon(Icons.point_of_sale),
        // label: const Text('Cobrar en datáfono Point'),
        // ),
      ],
    ),
  );
}

class _UnavailableAccount extends StatelessWidget {
  const _UnavailableAccount();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Trans Conecta')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Este perfil no está habilitado en Trans Conecta.'),
          TextButton(
            onPressed: signOutWithAuthBloc,
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    ),
  );
}
