import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../bloc/marketplace_scan_bloc.dart';

class MarketplaceScanPage extends StatelessWidget {
  const MarketplaceScanPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MarketplaceScanBloc(
        getIt<MarketplaceRepository>(),
        getIt<LocationService>(),
      ),
      child: const _MarketplaceScanView(),
    );
  }
}

class _MarketplaceScanView extends StatefulWidget {
  const _MarketplaceScanView();

  @override
  State<_MarketplaceScanView> createState() => _MarketplaceScanViewState();
}

class _MarketplaceScanViewState extends State<_MarketplaceScanView> {
  final _controller = MobileScannerController();
  final _manualController = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    _manualController.dispose();
    super.dispose();
  }

  void _submit(String raw) {
    final code = raw.trim();
    if (code.isEmpty) return;
    context.read<MarketplaceScanBloc>().add(MarketplaceScanSubmit(code));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MarketplaceScanBloc, MarketplaceScanState>(
      listenWhen: (previous, next) => previous.resultSeq != next.resultSeq,
      listener: (context, state) async {
        final store = state.store;
        if (store != null) {
          context.pushReplacement('/marketplace/stores/${store.storeId}');
          return;
        }
        final message = state.errorMessage;
        if (message != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
          await _controller.start();
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Escanear comercio')),
          body: Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      controller: _controller,
                      onDetect: (capture) {
                        if (state.busy) return;
                        final value = capture.barcodes
                            .map((barcode) => barcode.rawValue)
                            .whereType<String>()
                            .firstOrNull;
                        if (value != null) {
                          _controller.stop();
                          _submit(value);
                        }
                      },
                    ),
                    if (state.busy)
                      const ColoredBox(
                        color: Color(0x66000000),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  children: [
                    TextField(
                      controller: _manualController,
                      decoration: const InputDecoration(
                        labelText: 'CIERVO ID o código',
                        hintText: 'ciervo://business/22',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoButton(
                      label: 'Abrir comercio',
                      icon: Icons.storefront_outlined,
                      onPressed: state.busy
                          ? null
                          : () => _submit(_manualController.text),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
