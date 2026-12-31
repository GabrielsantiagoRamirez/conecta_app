import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/di/service_locator.dart';
import 'trans_conecta_pay_repository.dart';
import '../../core/network/network_client.dart';
import '../../core/utils/idempotency_key.dart';
import '../../shared/widgets/raw_qr_scanner_page.dart';

class TransConectaPayPage extends StatefulWidget {
  const TransConectaPayPage({super.key});

  @override
  State<TransConectaPayPage> createState() => _TransConectaPayPageState();
}

class _TransConectaPayPageState extends State<TransConectaPayPage> {
  static const _operations = {
    'transfer': 'Transferencia interna',
    'merchant': 'Pago comercial',
    'gift': 'Regalos y apoyos',
    'event': 'Pago de eventos',
  };
  final _repository = TransConectaPayRepository(getIt<NetworkClient>());
  Map<String, dynamic>? _qr;
  Map<String, dynamic>? _session;
  String? _authorizationKey;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No pudimos completar la consulta. Verifica tu conexión y vuelve a intentar.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() => _run(() async {
    final qr = await _repository.loadQr();
    if (mounted) setState(() => _qr = qr);
  });

  Future<void> _configure() async {
    final qr = _qr;
    if (qr == null) return;
    final allowed = (qr['allowedOperations'] as List? ?? const [])
        .whereType<String>()
        .toSet();
    final selected = (qr['operations'] as List? ?? const [])
        .whereType<String>()
        .toSet();
    final amount = TextEditingController(
      text: qr['fixedAmountClp']?.toString(),
    );
    var hours = (qr['expiresInHours'] as int?) ?? 24;
    try {
      final config = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (context, update) {
            final parsed = int.tryParse(amount.text);
            return AlertDialog(
              title: const Text('Configurar operaciones'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final entry in _operations.entries)
                      CheckboxListTile(
                        title: Text(entry.value),
                        value: selected.contains(entry.key),
                        onChanged: !allowed.contains(entry.key)
                            ? null
                            : (checked) {
                                update(() {
                                  if (checked == true) {
                                    selected.add(entry.key);
                                  } else {
                                    selected.remove(entry.key);
                                  }
                                });
                              },
                      ),
                    TextField(
                      controller: amount,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Importe fijo en CLP',
                        helperText: 'Vacío para importe variable',
                      ),
                      onChanged: (_) => update(() {}),
                    ),
                    DropdownButton<int>(
                      value: [1, 6, 24].contains(hours) ? hours : 24,
                      items: [
                        for (final h in [1, 6, 24])
                          DropdownMenuItem(
                            value: h,
                            child: Text('$h h de vigencia'),
                          ),
                      ],
                      onChanged: (value) => update(() => hours = value ?? 24),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed:
                      selected.isEmpty ||
                          (amount.text.isNotEmpty &&
                              (parsed == null || parsed <= 0))
                      ? null
                      : () => Navigator.pop(dialog, <String, dynamic>{
                          'operations': selected.toList(),
                          'fixedAmountClp': parsed,
                          'expiresInHours': hours,
                          'version': qr['version'],
                        }),
                  child: const Text('Guardar'),
                ),
              ],
            );
          },
        ),
      );
      if (!mounted || config == null) return;
      await _run(() async {
        final qr = await _repository.configureQr(config);
        if (mounted) setState(() => _qr = qr);
      });
    } finally {
      amount.dispose();
    }
  }

  Future<void> _scan() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            const RawQrScannerPage(title: 'Escanear QR de Trans Conecta'),
      ),
    );
    if (!mounted || raw == null) return;
    await _run(() async {
      final resolved = await _repository.resolve(raw);

      if (!mounted) return;
      final draft = await _selectOperation(resolved);
      if (draft == null || !mounted) return;
      final quote = await _repository.quote(draft);
      if (!mounted) return;
      setState(() {
        _session = quote;
        _authorizationKey = IdempotencyKey.generate();
      });
    });
  }

  Future<Map<String, dynamic>?> _selectOperation(
    Map<String, dynamic> resolved,
  ) async {
    final options = (resolved['operations'] as List? ?? const [])
        .whereType<String>()
        .where(_operations.containsKey)
        .toList();
    if (options.isEmpty) {
      throw const FormatException('QR sin operaciones elegibles');
    }
    var selected = options.first;
    final fixed = resolved['fixedAmountClp'] as int?;
    final amount = TextEditingController();
    try {
      return await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (context, update) {
            final clp = fixed ?? int.tryParse(amount.text);
            return AlertDialog(
              title: Text(
                '${resolved['recipientName'] ?? 'Operación detectada'}',
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButton<String>(
                    value: selected,
                    isExpanded: true,
                    items: [
                      for (final op in options)
                        DropdownMenuItem(
                          value: op,
                          child: Text(_operations[op]!),
                        ),
                    ],
                    onChanged: (value) =>
                        update(() => selected = value ?? selected),
                  ),
                  if (fixed != null)
                    Text(
                      '${MaterialLocalizations.of(context).formatDecimal(fixed)} CLP',
                    )
                  else
                    TextField(
                      controller: amount,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Importe en CLP',
                      ),
                      onChanged: (_) => update(() {}),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: clp == null || clp <= 0
                      ? null
                      : () => Navigator.pop(dialog, {
                          'resolutionId': resolved['resolutionId'],
                          'operation': selected,
                          'amountClp': clp,
                        }),
                  child: const Text('Revisar cobro'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      amount.dispose();
    }
  }

  Future<void> _updateSession({required bool authorize}) => _run(() async {
    final id = _session?['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Sesión inválida');
    }
    final session = await _repository.session(
      id,
      authorizationKey: authorize ? _authorizationKey : null,
    );
    if (mounted) setState(() => _session = session);
  });

  Future<void> _openCheckout(String link) => _run(() async {
    final uri = Uri.tryParse(link);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw const FormatException('Enlace de cobro inválido');
    }
  });

  Widget _payment(Map<String, dynamic> session) {
    final status = session['status'];
    final link = session['checkoutUrl'];
    final total = session['totalClp'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${session['recipientName'] ?? 'Pago'}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (total is int)
          Text(
            'Total ${MaterialLocalizations.of(context).formatDecimal(total)} CLP',
          ),
        if (session['feeClp'] case final int fee)
          Text(
            'Comisión ${MaterialLocalizations.of(context).formatDecimal(fee)} CLP',
          ),
        Text(switch (status) {
          'quoted' => 'Por confirmar',
          'pending' => 'Pendiente de confirmación',
          'confirmed' => 'Pago confirmado',
          'rejected' => 'Pago rechazado',
          'expired' => 'Solicitud vencida',
          _ => 'Consulta el estado de la operación',
        }),
        if (status == 'confirmed' && session['receiptId'] != null)
          SelectableText('Comprobante ${session['receiptId']}'),
        if (status == 'quoted' && total is int && total > 0)
          FilledButton(
            onPressed: _busy ? null : () => _updateSession(authorize: true),
            child: const Text('Autorizar pago'),
          ),
        if (status == 'pending' && link is String && link.isNotEmpty)
          FilledButton(
            onPressed: _busy ? null : () => _openCheckout(link),
            child: const Text('Abrir pago en Tupana'),
          ),
        OutlinedButton(
          onPressed: _busy ? null : () => _updateSession(authorize: false),
          child: const Text('Consultar estado'),
        ),
        TextButton(
          onPressed: _busy ? null : () => setState(() => _session = null),
          child: const Text('Volver a mi QR'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final raw = _qr?['payload'];
    return Scaffold(
      appBar: AppBar(title: const Text('Trans Conecta Pay')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (_session case final session?)
            _payment(session)
          else ...[
            Text(
              'Mi QR universal',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (raw is String && raw.isNotEmpty && _qr?['active'] == true) ...[
              Center(
                child: QrImageView(
                  data: raw,
                  size: 228,
                  backgroundColor: Colors.white,
                ),
              ),
              TextButton(
                onPressed: () => Clipboard.setData(ClipboardData(text: raw)),
                child: const Text('Copiar código'),
              ),
            ] else if (_qr != null)
              const Text('Tu QR está inactivo.'),
            if (_qr != null)
              OutlinedButton(
                onPressed: _busy ? null : _configure,
                child: const Text('Configurar operaciones'),
              )
            else
              OutlinedButton(
                onPressed: _busy ? null : _load,
                child: const Text('Consultar mi QR'),
              ),
            FilledButton.icon(
              onPressed: _busy ? null : _scan,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Escanear QR'),
            ),
          ],
        ],
      ),
    );
  }
}
