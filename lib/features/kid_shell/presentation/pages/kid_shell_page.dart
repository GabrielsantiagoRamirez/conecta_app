import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/lookup/business_lookup_hit.dart';
import '../../../../shared/lookup/business_lookup_page.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../kid_businesses/presentation/pages/kid_businesses_page.dart';
import '../../../kid_family_chat/presentation/pages/kid_family_page.dart';
import '../../../kid_pay_for_me/presentation/pages/kid_pay_for_me_list_page.dart';
import '../../../kid_pay_for_me/presentation/pages/kid_pay_for_me_request_page.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../identity/data/identity_trust_repository.dart';
import '../../../kid_profile/presentation/pages/kid_profile_page.dart';
import '../../../kid_wallet/presentation/pages/kid_wallet_page.dart';
import '../../../onboarding/entry_permissions_prompt.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart'
    as kids_v2;
import '../bloc/kid_home_bloc.dart';

class KidShellPage extends StatefulWidget {
  const KidShellPage({super.key});

  @override
  State<KidShellPage> createState() => _KidShellPageState();
}

class _KidShellPageState extends State<KidShellPage> {
  int _index = 2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(EntryPermissionsPrompt.showIfNeeded(context));
    });
  }

  Widget _pageForIndex(int index) => switch (index) {
    0 => const KidWalletPage(),
    1 => const KidBusinessesPage(),
    2 => const KidHomePage(),
    3 => const KidFamilyPage(),
    4 => const KidProfilePage(),
    _ => const KidWalletPage(),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pageForIndex(_index),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Wallet',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Comercios',
          ),
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.family_restroom_outlined),
            selectedIcon: Icon(Icons.family_restroom),
            label: 'Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}

class KidHomePage extends StatelessWidget {
  const KidHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidHomeBloc(
        getIt<KidMeRepository>(),
        getIt<kids_v2.KidsRepository>(),
        getIt<IdentityTrustRepository>(),
      )..add(const KidHomeStarted()),
      child: const _KidHomeView(),
    );
  }
}

class _KidHomeView extends StatelessWidget {
  const _KidHomeView();

  double _num(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<KidHomeBloc>().state;
    final home = state.home;
    final security = state.security;
    final clubAuth = state.clubAuth;
    final loading =
        state.status == KidHomeStatus.initial ||
        state.status == KidHomeStatus.loading;
    final error = state.errorMessage;
    final name = (home?['name'] ?? 'amigo').toString();
    final wallet = home?['wallet'];
    final balance = wallet is Map
        ? _num(wallet['availableBalance'] ?? wallet['balance'])
        : 0.0;
    final held = wallet is Map ? _num(wallet['heldBalance']) : 0.0;
    final unread = home?['unreadFamilyMessages'] ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Ciervo Kids')),
      body: RefreshIndicator(
        onRefresh: () async =>
            context.read<KidHomeBloc>().add(const KidHomeStarted()),
        child: loading
            ? ListView(
                padding: pagePaddingOf(context),
                children: const [CiervoLoadingState(itemCount: 3)],
              )
            : error != null
            ? ListView(
                padding: pagePaddingOf(context),
                children: [
                  Text(error, textAlign: TextAlign.center),
                  TextButton(
                    onPressed: () => context.read<KidHomeBloc>().add(
                      const KidHomeStarted(),
                    ),
                    child: const Text('Reintentar'),
                  ),
                ],
              )
            : ListView(
                padding: pagePaddingOf(context),
                children: [
                  Text(
                    'Hola, $name',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  CiervoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Saldo disponible',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          'COP ${balance.toStringAsFixed(0)}',
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                        if (held > 0) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'COP ${held.toStringAsFixed(0)} retenidos en pagos pendientes.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (clubAuth != null &&
                      (clubAuth.needsMaster || clubAuth.isDenied)) ...[
                    const SizedBox(height: AppSpacing.md),
                    CiervoCard(
                      child: Text(clubAuth.userMessage),
                    ),
                  ],
                  if (security?.locked == true) ...[
                    const SizedBox(height: AppSpacing.md),
                    CiervoCard(
                      child: Text(
                        security!.reason?.trim().isNotEmpty == true
                            ? security.reason!
                            : 'CIERVO Shield bloqueó tu cuenta. Tu tutor principal debe desbloquearla.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ] else if (security != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Shield ${security.attempts}/${security.maxAttempts} intentos',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  CiervoButton(
                    label: 'Solicitar pago',
                    icon: Icons.request_page_outlined,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const KidPayForMeRequestPage(),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  CiervoButton(
                    label: 'Escanear o buscar comercio',
                    icon: Icons.qr_code_scanner,
                    variant: CiervoButtonVariant.secondary,
                    onPressed: () async {
                      final picked = await Navigator.of(context)
                          .push<BusinessLookupHit>(
                        MaterialPageRoute(
                          builder: (_) => const BusinessLookupPage(),
                        ),
                      );
                      if (!context.mounted || picked == null) return;
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => KidPayForMeRequestPage(
                            businessId: picked.id,
                            businessName: picked.name,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _QuickTile(
                    icon: Icons.history,
                    title: 'Historial',
                    subtitle: 'Tus solicitudes y estados',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const KidPayForMeListPage(),
                      ),
                    ),
                  ),
                  _QuickTile(
                    icon: Icons.chat_bubble_outline,
                    title: 'Chat',
                    subtitle: unread == 0
                        ? 'Habla con tu tutor'
                        : '$unread sin leer',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const KidFamilyPage()),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: CiervoCard(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: onTap != null ? const Icon(Icons.chevron_right) : null,
          onTap: onTap,
        ),
      ),
    );
  }
}
