import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../shared/widgets/ciervo_brand_loader.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../bloc/kid_wallet_bloc.dart';
import '../widgets/kid_premium_wallet_dashboard.dart';

class KidWalletPage extends StatelessWidget {
  const KidWalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidWalletBloc(
        getIt<KidMeRepository>(),
        getIt<KidsRepository>(),
      )..add(const KidWalletStarted()),
      child: const _KidWalletView(),
    );
  }
}

class _KidWalletView extends StatelessWidget {
  const _KidWalletView();

  double _num(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  List<Map<String, dynamic>> _movements(Map<String, dynamic>? wallet) {
    final raw = wallet?['lastMovements'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String _userName(KidWalletState state) =>
      state.typedName?.trim().isNotEmpty == true
      ? state.typedName!
      : state.profile?.greetingName ?? 'amigo';

  double _availableBalance(Map<String, dynamic>? wallet) {
    final available = _num(wallet?['availableBalance']);
    if (available > 0) return available;
    final balance = _num(wallet?['balance']);
    final held = _num(wallet?['heldBalance']);
    return balance - held;
  }

  double _monthlyLimit(Map<String, dynamic>? wallet) {
    final limits = wallet?['spendingLimits'];
    return _num(
      wallet?['monthlyLimit'] ??
          wallet?['monthlySpendingLimit'] ??
          (limits is Map ? limits['monthlyLimit'] ?? limits['monthly'] : null),
    );
  }

  double _monthlySpent(Map<String, dynamic>? wallet) {
    return _num(
      wallet?['monthlySpent'] ??
          wallet?['spentThisMonth'] ??
          wallet?['monthSpent'],
    );
  }

  bool? _shieldLocked(Map<String, dynamic>? wallet) {
    final security = wallet?['securityStatus'];
    final raw =
        wallet?['status'] ??
        wallet?['securityState'] ??
        (security is Map ? security['status'] : null);
    if (raw == null || '$raw'.trim().isEmpty) return null;
    final status = '$raw'.toLowerCase();
    if (status.contains('lock') || status.contains('block')) return true;
    if (status.contains('active') ||
        status.contains('unlock') ||
        status.contains('enabled')) {
      return false;
    }
    return null;
  }

  bool _needsNfcPreregistration(KidWalletState state) {
    final nfc = state.nfcStatus;
    if (nfc == null || nfc.enabled) return false;
    final status = nfc.status?.toLowerCase() ?? '';
    return status.isEmpty ||
        status.contains('pending') ||
        status.contains('pendiente') ||
        status.contains('not_approved') ||
        status.contains('no aprobado') ||
        status.contains('reject');
  }

  String _masked(String? value, bool show) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'No disponible';
    if (show || text.length <= 8) return text;
    return '${text.substring(0, 4)}••••${text.substring(text.length - 4)}';
  }

  Future<void> _copyId(BuildContext context, String? value, String label) async {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$label copiado de forma segura.')));
  }

  String _cardLast4(Map<String, dynamic>? wallet) {
    final card = wallet?['card'];
    final raw =
        wallet?['cardLast4'] ??
        wallet?['last4'] ??
        (card is Map ? card['last4'] ?? card['lastFour'] : null);
    final digits = '$raw'.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 4 ? digits.substring(digits.length - 4) : '••••';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<KidWalletBloc>().state;
    final wallet = state.wallet;
    final loading =
        state.status == KidWalletStatus.initial ||
        state.status == KidWalletStatus.loading;
    return Scaffold(
      appBar: AppBar(title: const Text('Mi wallet')),
      body: loading
          ? const CiervoBrandLoader(message: 'Cargando tu wallet')
          : state.errorMessage != null && wallet == null
          ? CiervoErrorState(
              title: 'No pudimos cargar tu wallet',
              description: state.errorMessage!,
              onRetry: () => context.read<KidWalletBloc>().add(
                const KidWalletStarted(),
              ),
            )
          : Column(
              children: [
                if (state.nfcStatus != null)
                  ListTile(
                    key: const Key('kidNfcStatus'),
                    leading: const Icon(Icons.nfc),
                    title: Text(
                      state.nfcStatus!.enabled
                          ? 'NFC habilitado'
                          : 'NFC pendiente',
                    ),
                    subtitle: Text(
                      state.nfcStatus!.status ?? 'Esperando aprobación',
                    ),
                  ),
                if (_needsNfcPreregistration(state))
                  Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Datos para prerregistro',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const Text(
                            'Compártelos solo con tu tutor o soporte oficial.',
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Device ID'),
                            subtitle: Text(
                              _masked(state.deviceId, state.showRegistrationIds),
                            ),
                            trailing: IconButton(
                              tooltip: 'Copiar Device ID',
                              onPressed: state.deviceId == null
                                  ? null
                                  : () => _copyId(
                                      context,
                                      state.deviceId,
                                      'Device ID',
                                    ),
                              icon: const Icon(Icons.copy),
                            ),
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Firebase UID'),
                            subtitle: Text(
                              _masked(
                                state.firebaseUid,
                                state.showRegistrationIds,
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: 'Copiar Firebase UID',
                              onPressed: state.firebaseUid == null
                                  ? null
                                  : () => _copyId(
                                      context,
                                      state.firebaseUid,
                                      'Firebase UID',
                                    ),
                              icon: const Icon(Icons.copy),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => context.read<KidWalletBloc>().add(
                              const KidWalletToggleIds(),
                            ),
                            icon: Icon(
                              state.showRegistrationIds
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            label: Text(
                              state.showRegistrationIds
                                  ? 'Ocultar identificadores'
                                  : 'Mostrar identificadores',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: KidPremiumWalletDashboard(
                    userName: _userName(state),
                    balance: _availableBalance(wallet),
                    heldBalance: _num(wallet?['heldBalance']),
                    currency: '${wallet?['currency'] ?? 'COP'}',
                    movements: _movements(wallet),
                    monthlySpent: _monthlySpent(wallet),
                    monthlyLimit: _monthlyLimit(wallet),
                    shieldLocked: _shieldLocked(wallet),
                    cardLast4: _cardLast4(wallet),
                    photoUrl: state.profile?.photoUrl ?? '',
                    firstName: state.profile?.firstName ?? '',
                    lastName: state.profile?.lastName ?? '',
                    username: state.profile?.username ?? '',
                    ciervoUserCode: state.profile?.ciervoUserCode ?? '',
                    cardKind: 'KIDS',
                    cardStatus: '${wallet?['status'] ?? 'ACTIVA'}'.toUpperCase(),
                    onRefresh: () async => context.read<KidWalletBloc>().add(
                      const KidWalletStarted(),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
