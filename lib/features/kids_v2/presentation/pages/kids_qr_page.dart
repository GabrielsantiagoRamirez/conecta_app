import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/device/device_installation_service.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../../kid_pay_for_me/presentation/pages/kid_pay_for_me_request_page.dart';
import '../../data/realtime/kids_realtime_controller.dart';
import '../../data/repositories/kids_v2_repositories.dart';
import '../../domain/models/kids_v2_models.dart';
import '../bloc/kids_qr_bloc.dart';

class KidsQrBootstrapPage extends StatelessWidget {
  const KidsQrBootstrapPage({
    required this.kidId,
    this.sessionNamespace = 'anonymous',
    super.key,
  });

  final int kidId;
  final String sessionNamespace;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidsQrBloc(
        repository: getIt<KidsRepository>(),
        realtime: getIt<KidsRealtimeRepository>(),
        installation: getIt<DeviceInstallationService>(),
        kidId: kidId,
        cursorStore: SecureStorageKidsRealtimeCursorStore(
          getIt<SecureStorage>(),
          sessionNamespace: sessionNamespace,
        ),
      )..add(const KidsQrStarted())
        ..add(const KidsQrRequestCamera()),
      child: const _KidsQrView(),
    );
  }
}

class _KidsQrView extends StatefulWidget {
  const _KidsQrView();

  @override
  State<_KidsQrView> createState() => _KidsQrViewState();
}

class _KidsQrViewState extends State<_KidsQrView> with WidgetsBindingObserver {
  final _qr = TextEditingController();
  final _amount = TextEditingController();
  final _scanner = MobileScannerController();
  int _handledRestart = 0;
  bool _offeringTutor = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final bloc = context.read<KidsQrBloc>();
    if (state == AppLifecycleState.resumed) {
      bloc.add(const KidsQrResume());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      bloc.add(const KidsQrPause());
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final bloc = context.read<KidsQrBloc>();
    if (bloc.state.loading || bloc.state.session != null) return;
    final value = capture.barcodes
        .map((barcode) => barcode.rawValue?.trim())
        .whereType<String>()
        .where((item) => item.isNotEmpty)
        .firstOrNull;
    if (value == null) return;
    await _scanner.stop();
    _qr.text = value;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _qr.dispose();
    _amount.dispose();
    _scanner.dispose();
    super.dispose();
  }

  void _scan() {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (_qr.text.trim().isEmpty || amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un QR y un monto válido.')),
      );
      return;
    }
    context.read<KidsQrBloc>().add(
      KidsQrScan(merchantQr: _qr.text, amount: amount),
    );
  }

  Future<void> _offerTutor(KidsQrState state) async {
    final merchant = state.session?.merchant ?? const <String, dynamic>{};
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Saldo insuficiente'),
        content: const Text(
          'Puedes pedir recarga o que tu tutor pague este comercio. No se cobra una tarjeta de respaldo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Pedir a mi tutor'),
          ),
        ],
      ),
    );
    if (go == true && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => KidPayForMeRequestPage(
            businessId: '${merchant['id'] ?? merchant['businessId'] ?? ''}',
            businessName:
                '${merchant['name'] ?? merchant['businessName'] ?? ''}',
          ),
        ),
      );
    }
    if (!mounted) return;
    context.read<KidsQrBloc>().add(const KidsQrClearOffer());
  }

  void _reset() {
    _qr.clear();
    _amount.clear();
    context.read<KidsQrBloc>().add(const KidsQrReset());
  }

  String _phaseLabel(KidsRealtimePhase phase) => switch (phase) {
    KidsRealtimePhase.stopped => 'detenido',
    KidsRealtimePhase.catchingUp => 'recuperando eventos',
    KidsRealtimePhase.live => 'en vivo',
    KidsRealtimePhase.pollingFallback => 'respaldo por consultas',
    KidsRealtimePhase.reconnecting => 'reconectando',
    KidsRealtimePhase.paused => 'pausado',
  };

  void _restartCamera(KidsQrState state) {
    if (state.restartCameraSeq == _handledRestart) return;
    _handledRestart = state.restartCameraSeq;
    if (!state.cameraReady || state.session != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_scanner.start());
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidsQrBloc, KidsQrState>(
      listenWhen: (previous, current) =>
          previous.restartCameraSeq != current.restartCameraSeq ||
          previous.offerTutor != current.offerTutor,
      listener: (context, state) async {
        _restartCamera(state);
        if (!state.offerTutor || _offeringTutor) return;
        _offeringTutor = true;
        await _offerTutor(state);
        _offeringTutor = false;
      },
      builder: (context, state) {
        final session = state.session;
        final shield = state.shield;
        final realtime = state.realtime;
        return Scaffold(
          appBar: AppBar(title: const Text('QR Kids')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                height: 230,
                child: state.cameraReady && session == null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: MobileScanner(
                          controller: _scanner,
                          onDetect: _onDetect,
                        ),
                      )
                    : Center(
                        child: session == null
                            ? OutlinedButton.icon(
                                onPressed: () => context
                                    .read<KidsQrBloc>()
                                    .add(const KidsQrRequestCamera()),
                                icon: const Icon(Icons.camera_alt_outlined),
                                label: const Text('Habilitar cámara'),
                              )
                            : const Icon(Icons.qr_code_scanner, size: 72),
                      ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _qr,
                builder: (context, value, _) {
                  if (value.text.isEmpty || session != null) {
                    return const SizedBox.shrink();
                  }
                  return const ListTile(
                    leading: Icon(Icons.check_circle_outline),
                    title: Text('QR leído correctamente'),
                  );
                },
              ),
              TextField(
                controller: _qr,
                enabled: !state.loading && session == null,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'QR o Ciervo ID del comercio',
                  hintText: 'Escanea o escribe CV000022 / CIERVO-MERCHANT-…',
                  prefixIcon: Icon(Icons.storefront_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                enabled: !state.loading && session == null,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Monto'),
              ),
              const SizedBox(height: 16),
              if (session == null)
                FilledButton(
                  onPressed: state.loading || !state.deviceReady ? null : _scan,
                  child: const Text('Validar QR'),
                )
              else ...[
                ListTile(
                  title: Text('${session.amount} ${session.currency}'),
                  subtitle: Text(
                    session.approvalRequired
                        ? 'Requiere aprobación del tutor'
                        : 'Sesión de pago creada',
                  ),
                ),
                if (shield != null)
                  Card(
                    key: const Key('kidsShieldDecision'),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            shield.rejected
                                ? 'Shield: rejected'
                                : shield.decision.requiresApproval
                                ? 'Shield: requiresApproval'
                                : 'Shield: allowed',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text('allowed: ${shield.decision.allowed}'),
                          Text(
                            'requiresApproval: ${shield.decision.requiresApproval}',
                          ),
                          Text('rejected: ${shield.rejected}'),
                          if (shield.decision.ruleMatched != null)
                            Text('ruleMatched: ${shield.decision.ruleMatched}'),
                          if (shield.decision.reason != null)
                            Text('reason: ${shield.decision.reason}'),
                          if (shield.attemptRegistered)
                            const Text('Intento de seguridad registrado'),
                        ],
                      ),
                    ),
                  ),
                _StatusTile(label: 'Tracking', value: state.tracking),
                if (session.approvalRequired ||
                    shield?.decision.requiresApproval == true)
                  _StatusTile(label: 'Aprobación', value: state.approval),
                ListTile(
                  leading: const Icon(Icons.sync),
                  title: Text('Tiempo real: ${_phaseLabel(realtime.phase)}'),
                  subtitle: Text(
                    realtime.lastEvent == null
                        ? 'Cursor ${realtime.cursor}'
                        : 'Último evento: ${realtime.lastEvent!.type} · '
                              'cursor ${realtime.cursor}',
                  ),
                ),
                FilledButton(
                  onPressed: state.loading || !state.canConfirm
                      ? null
                      : () => context.read<KidsQrBloc>().add(
                          const KidsQrConfirm(),
                        ),
                  child: const Text('Confirmar pago'),
                ),
                TextButton(
                  onPressed: _reset,
                  child: const Text('Escanear otro QR'),
                ),
              ],
              if (state.loading)
                const Center(child: CircularProgressIndicator()),
              if (state.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    state.errorMessage!,
                    key: const Key('kidsQrMessage'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({required this.label, required this.value});

  final String label;
  final KidsPaymentStatusSnapshot? value;

  @override
  Widget build(BuildContext context) {
    final snapshot = value;
    return ListTile(
      leading: Icon(snapshot?.terminal == true ? Icons.flag : Icons.schedule),
      title: Text(label),
      subtitle: Text(
        snapshot == null
            ? 'Consultando…'
            : '${snapshot.statusLabel}'
                  '${snapshot.reason == null ? '' : ' · ${snapshot.reason}'}',
      ),
    );
  }
}
