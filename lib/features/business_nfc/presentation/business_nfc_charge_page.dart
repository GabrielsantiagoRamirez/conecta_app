import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/errors/user_error_message.dart';
import '../../../core/nfc/nfc_tag_reader.dart';
import '../../../core/permissions/permission_kind.dart';
import '../../../core/permissions/permission_manager.dart';
import '../../../core/utils/idempotency_key.dart';
import '../data/business_nfc_repository.dart';
import '../domain/business_nfc_models.dart';
import 'bloc/business_nfc_bloc.dart';

class BusinessNfcChargePage extends StatelessWidget {
  const BusinessNfcChargePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BusinessNfcBloc(getIt<BusinessNfcRepository>()),
      child: const _BusinessNfcChargeView(),
    );
  }
}

class _BusinessNfcChargeView extends StatefulWidget {
  const _BusinessNfcChargeView();

  @override
  State<_BusinessNfcChargeView> createState() => _BusinessNfcChargeViewState();
}

class _BusinessNfcChargeViewState extends State<_BusinessNfcChargeView> {
  final _payload = TextEditingController();
  String _idempotencyKey = IdempotencyKey.generate('wallet-nfc-charge');
  String? _scanMessage;
  bool _scanning = false;

  @override
  void dispose() {
    _payload.clear();
    _payload.dispose();
    super.dispose();
  }

  Future<void> _readNfc() async {
    final available = await PermissionManager.instance.ensure(
      context,
      AppPermissionKind.nfc,
    );
    if (!available || !mounted) {
      setState(
        () => _scanMessage = 'NFC no está disponible o está desactivado.',
      );
      return;
    }
    setState(() {
      _scanning = true;
      _scanMessage = 'Acerca el dispositivo o tarjeta NFC.';
    });
    final payload = await NfcTagReader.readPayload();
    if (!mounted) return;
    setState(() {
      _scanning = false;
      if (payload == null || payload.isEmpty) {
        _scanMessage = 'No encontramos una credencial NFC válida.';
      } else {
        _payload.text = payload;
        _scanMessage = 'Credencial NFC leída. Valídala antes de cobrar.';
      }
    });
  }

  BusinessNfcCredential _readCredential() {
    final decoded = jsonDecode(_payload.text.trim());
    if (decoded is! Map) throw const FormatException('Payload NFC inválido.');
    final credential = BusinessNfcCredential.fromPayload(
      Map<String, dynamic>.from(decoded),
    );
    if (credential.sessionId <= 0 || credential.token.isEmpty) {
      throw const FormatException('El payload no contiene sesión y token.');
    }
    return credential;
  }

  Future<void> _validate() async {
    try {
      final credential = _readCredential();
      await context.read<BusinessNfcBloc>().run(
        BusinessNfcValidateRequested(credential),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _scanMessage = UserErrorMessage.from(error));
    }
  }

  Future<void> _charge(BusinessNfcState state) async {
    final credential = state.credential;
    final validation = state.validation;
    if (credential == null || validation?.valid != true) return;
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Confirmar cobro NFC'),
            content: Text(
              'Cobrar ${validation!.currency ?? ''} '
              '${validation.amount?.toStringAsFixed(2) ?? ''}?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Cobrar'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    await context.read<BusinessNfcBloc>().run(
      BusinessNfcChargeRequested(
        credential: credential,
        idempotencyKey: _idempotencyKey,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BusinessNfcBloc, BusinessNfcState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        if (state.effect == BusinessNfcEffect.charged) {
          _payload.clear();
          _idempotencyKey = IdempotencyKey.generate('wallet-nfc-charge');
          setState(() => _scanMessage = null);
        }
      },
      builder: (context, state) {
        final validation = state.validation;
        final busy = state.busy || _scanning;
        final message = state.message ?? _scanMessage;
        return Scaffold(
          appBar: AppBar(title: const Text('Cobro NFC')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Lee el UID / payload Ciervo para cobrar wallet o tarjeta tokenizada. '
                'No acerques el plástico Ciervo al Point: el datáfono cobra la '
                'tarjeta bancaria del cliente. Para empujar monto al aparato usá '
                'Cobrar en datáfono Point.',
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: busy ? null : _readNfc,
                icon: const Icon(Icons.nfc),
                label: const Text('Leer NFC'),
              ),
              TextField(
                controller: _payload,
                minLines: 2,
                maxLines: 4,
                autocorrect: false,
                enableSuggestions: false,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Payload NFC'),
              ),
              FilledButton(
                onPressed: busy ? null : _validate,
                child: const Text('Validar'),
              ),
              if (validation?.valid == true)
                Card(
                  child: ListTile(
                    title: Text(
                      '${validation?.currency ?? ''} '
                      '${validation?.amount?.toStringAsFixed(2) ?? ''}',
                    ),
                    subtitle: Text(
                      validation?.customerName ??
                          validation?.description ??
                          'Sesión validada',
                    ),
                  ),
                ),
              if (validation?.valid == true)
                FilledButton.icon(
                  onPressed: busy ? null : () => _charge(state),
                  icon: const Icon(Icons.contactless_outlined),
                  label: const Text('Confirmar cobro'),
                ),
              if (busy) const LinearProgressIndicator(),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(message),
                ),
            ],
          ),
        );
      },
    );
  }
}
