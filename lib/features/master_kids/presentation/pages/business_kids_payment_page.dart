import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/permissions/app_permission_service.dart';
import '../../../../shared/widgets/raw_qr_scanner_page.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../bloc/business_kids_payment_bloc.dart';

class BusinessKidsPaymentPage extends StatelessWidget {
  const BusinessKidsPaymentPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          BusinessKidsPaymentBloc(getIt<MasterKidsRepository>())
            ..add(BusinessKidsPaymentStarted()),
      child: const _BusinessKidsPaymentView(),
    );
  }
}

class _BusinessKidsPaymentView extends StatefulWidget {
  const _BusinessKidsPaymentView();

  @override
  State<_BusinessKidsPaymentView> createState() =>
      _BusinessKidsPaymentViewState();
}

class _BusinessKidsPaymentViewState extends State<_BusinessKidsPaymentView> {
  final _token = TextEditingController();
  final _pin = TextEditingController();
  bool _executeInFlight = false;

  @override
  void dispose() {
    _token.clear();
    _pin.clear();
    _token.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const RawQrScannerPage(
          title: 'QR de autorización Kids',
          hint: 'Escanea el QR del tutor o del menor autorizado.',
        ),
      ),
    );
    if (!mounted || raw == null || raw.trim().isEmpty) return;
    _token.text = _tokenFromScan(raw);
  }

  String _tokenFromScan(String raw) {
    final value = raw.trim();
    const prefix = 'ciervo://kids-auth/';
    if (value.toLowerCase().startsWith(prefix)) {
      return value.substring(prefix.length);
    }
    return value;
  }

  void _validate() {
    if (_token.text.trim().isEmpty || _pin.text.trim().isEmpty) return;
    context.read<BusinessKidsPaymentBloc>().add(
      BusinessKidsPaymentValidate(
        token: _token.text.trim(),
        pin: _pin.text.trim(),
      ),
    );
  }

  Future<void> _execute() async {
    if (_executeInFlight) return;
    final bloc = context.read<BusinessKidsPaymentBloc>();
    if (bloc.state.validation?.valid != true) return;
    _executeInFlight = true;
    bloc.add(BusinessKidsPaymentBusy());
    try {
      final granted = await getIt<AppPermissionService>()
          .requestLocationIfNeeded();
      if (!mounted) return;
      if (!granted) {
        bloc.add(
          BusinessKidsPaymentReport(
            'La ubicación es obligatoria para ejecutar pagos protegidos por geocerca.',
          ),
        );
        return;
      }
      final location = await getIt<LocationService>().currentLocation();
      if (!mounted) return;
      bloc.add(
        BusinessKidsPaymentExecute(
          token: _token.text.trim(),
          pin: _pin.text.trim(),
          latitude: location.latitude,
          longitude: location.longitude,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      bloc.add(BusinessKidsPaymentReport(UserErrorMessage.from(error)));
    } finally {
      _executeInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BusinessKidsPaymentBloc, BusinessKidsPaymentState>(
      listenWhen: (previous, current) =>
          previous.clearFieldsId != current.clearFieldsId,
      listener: (context, state) {
        _token.clear();
        _pin.clear();
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Cobro autorizado Kids')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Sesión de comercio. Valida token + PIN y cobra una sola vez. La autorización dura 3 minutos.',
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: state.loading ? null : _scan,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear QR de autorización'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _token,
                autocorrect: false,
                enableSuggestions: false,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Token'),
              ),
              TextField(
                controller: _pin,
                autocorrect: false,
                enableSuggestions: false,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'PIN'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: state.loading ? null : _validate,
                child: const Text('Validar credencial'),
              ),
              if (state.validation?.valid == true)
                FilledButton.icon(
                  icon: const Icon(Icons.point_of_sale_outlined),
                  onPressed: state.loading ? null : _execute,
                  label: const Text('Ejecutar pago'),
                ),
              if (state.loading) const LinearProgressIndicator(),
              if (state.message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(state.message!),
                ),
            ],
          ),
        );
      },
    );
  }
}
