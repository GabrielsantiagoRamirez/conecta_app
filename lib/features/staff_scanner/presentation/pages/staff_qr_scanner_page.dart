import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/permissions/app_permission_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../data/staff_scanner_repository.dart';
import '../../domain/entities/staff_scanner_models.dart';
import '../bloc/staff_scanner_bloc.dart';

class StaffQrScannerPage extends StatefulWidget {
  const StaffQrScannerPage({required this.permissions, super.key});

  final StaffPermissions permissions;

  @override
  State<StaffQrScannerPage> createState() => _StaffQrScannerPageState();
}

class _StaffQrScannerPageState extends State<StaffQrScannerPage> {
  final _controller = MobileScannerController();
  bool _cameraReady = false;
  String? _cameraError;

  @override
  void initState() {
    super.initState();
    _ensureCamera();
  }

  Future<void> _ensureCamera() async {
    final granted = await getIt<AppPermissionService>().requestCameraIfNeeded();
    if (!mounted) return;
    setState(() {
      _cameraReady = granted;
      if (!granted) {
        _cameraError =
            'Necesitamos acceso a la cámara para escanear códigos QR.';
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StaffScannerBloc(
        getIt<StaffScannerRepository>(),
        getIt<AuthRepository>(),
      ),
      child: _StaffQrScannerView(
        permissions: widget.permissions,
        controller: _controller,
        cameraReady: _cameraReady,
        cameraError: _cameraError,
      ),
    );
  }
}

class _StaffQrScannerView extends StatelessWidget {
  const _StaffQrScannerView({
    required this.permissions,
    required this.controller,
    required this.cameraReady,
    required this.cameraError,
  });

  final StaffPermissions permissions;
  final MobileScannerController controller;
  final bool cameraReady;
  final String? cameraError;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StaffScannerBloc>().state;
    final error = state.errorMessage ?? cameraError;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escanear QR'),
        actions: [
          IconButton(
            tooltip: 'Reiniciar lector',
            onPressed: () => _reset(context),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (cameraReady)
                  MobileScanner(
                    controller: controller,
                    onDetect: (capture) => _onDetect(context, capture),
                  )
                else
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(cameraError ?? 'Preparando cámara...'),
                    ),
                  ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white70, width: 2),
                  ),
                ),
                if (state.busy)
                  const ColoredBox(
                    color: Color(0x66000000),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: _ResultPanel(
                validation: state.validation,
                redeemResult: state.redeemResult,
                error: error,
                isBusy: state.busy,
                canRedeem: permissions.canRedeem,
                onRedeem: () => context.read<StaffScannerBloc>().add(
                  const StaffScannerRedeem(),
                ),
                onReset: () => _reset(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onDetect(BuildContext context, BarcodeCapture capture) async {
    final bloc = context.read<StaffScannerBloc>();
    final state = bloc.state;
    if (state.busy || state.validation != null || state.errorMessage != null) {
      return;
    }
    if (cameraError != null) return;
    String? payload;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value != null && value.isNotEmpty) {
        payload = value;
        break;
      }
    }
    if (payload == null) return;
    await controller.stop();
    if (!context.mounted) return;
    context.read<StaffScannerBloc>().add(StaffScannerValidate(payload));
  }

  Future<void> _reset(BuildContext context) async {
    context.read<StaffScannerBloc>().add(const StaffScannerReset());
    await controller.start();
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.validation,
    required this.redeemResult,
    required this.error,
    required this.isBusy,
    required this.canRedeem,
    required this.onRedeem,
    required this.onReset,
  });

  final StaffQrValidation? validation;
  final StaffQrRedeemResult? redeemResult;
  final String? error;
  final bool isBusy;
  final bool canRedeem;
  final VoidCallback onRedeem;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return _StatusCard(
        color: Theme.of(context).colorScheme.error,
        icon: Icons.cancel_outlined,
        title: 'QR no valido',
        lines: [error!],
        action: OutlinedButton.icon(
          onPressed: onReset,
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Escanear otro'),
        ),
      );
    }

    if (redeemResult != null) {
      final result = redeemResult!;
      return _StatusCard(
        color: Colors.green,
        icon: Icons.verified_outlined,
        title: result.redeemed ? 'Uso confirmado' : 'Resultado recibido',
        lines: [
          if (result.status != null) 'Estado: ${result.status}',
          if (result.redeemedBy != null) 'Por: ${result.redeemedBy}',
          if (result.redeemedAt != null)
            'Fecha: ${result.redeemedAt!.toLocal().toString().substring(0, 16)}',
          if (result.message != null) result.message!,
        ],
        action: OutlinedButton.icon(
          onPressed: onReset,
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Escanear otro'),
        ),
      );
    }

    final result = validation;
    if (result == null) {
      return const _StatusCard(
        color: Colors.blueGrey,
        icon: Icons.qr_code_scanner,
        title: 'Apunta al QR del cliente',
        lines: ['La validacion se hara con tu sesion de personal.'],
      );
    }

    final color = _colorFor(result);
    return _StatusCard(
      color: color,
      icon: result.valid ? Icons.check_circle_outline : Icons.cancel_outlined,
      title: result.valid ? 'QR valido' : 'QR rechazado',
      lines: [
        if (result.title != null) result.title!,
        if (result.ownerName != null) 'Cliente: ${result.ownerName}',
        if (result.type != null) 'Tipo: ${result.type}',
        if (result.status != null) 'Estado: ${result.status}',
        if (result.message != null) result.message!,
      ],
      action: result.valid && result.canRedeem && canRedeem
          ? CiervoButton(
              label: isBusy ? 'Confirmando' : 'Confirmar uso',
              icon: Icons.verified,
              state: isBusy
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: onRedeem,
            )
          : OutlinedButton.icon(
              onPressed: onReset,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Escanear otro'),
            ),
    );
  }

  Color _colorFor(StaffQrValidation result) {
    final status = result.status?.toLowerCase() ?? '';
    if (!result.valid) return Colors.red;
    if (status.contains('used')) return Colors.grey;
    if (status.contains('expired')) return Colors.orange;
    return Colors.green;
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.color,
    required this.icon,
    required this.title,
    required this.lines,
    this.action,
  });

  final Color color;
  final IconData icon;
  final String title;
  final List<String> lines;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: color),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          ...lines.map((line) => Text(line, textAlign: TextAlign.center)),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.lg),
            action!,
          ],
        ],
      ),
    ),
  );
}
