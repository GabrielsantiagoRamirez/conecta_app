import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/di/service_locator.dart';
import '../../core/permissions/app_permission_service.dart';
import '../../core/theme/app_spacing.dart';

class RawQrScannerPage extends StatefulWidget {
  const RawQrScannerPage({
    this.title = 'Escanear QR',
    this.hint = 'Apunta al código QR.',
    super.key,
  });

  final String title;
  final String hint;

  @override
  State<RawQrScannerPage> createState() => _RawQrScannerPageState();
}

class _RawQrScannerPageState extends State<RawQrScannerPage> {
  final _controller = MobileScannerController();
  bool _cameraReady = false;
  bool _handled = false;
  String? _error;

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
      _error = granted
          ? null
          : 'Necesitamos acceso a la cámara para escanear el QR.';
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.trim().isEmpty) continue;
      _handled = true;
      Navigator.of(context).pop(raw.trim());
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(
            child: _cameraReady
                ? MobileScanner(controller: _controller, onDetect: _onDetect)
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(_error ?? 'Preparando cámara…'),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              widget.hint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
