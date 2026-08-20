import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../../shared/widgets/ciervo_qr_view.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';

class MasterPaymentRequestsPage extends StatefulWidget {
  const MasterPaymentRequestsPage({
    required this.masterRepository,
    required this.kidsRepository,
    super.key,
  });

  final MasterKidsRepository masterRepository;
  final KidsRepository kidsRepository;

  @override
  State<MasterPaymentRequestsPage> createState() =>
      _MasterPaymentRequestsPageState();
}

class _MasterPaymentRequestsPageState extends State<MasterPaymentRequestsPage> {
  List<PaymentRequest> _items = const [];
  bool _loading = true;
  int? _actingId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.masterRepository.pendingPaymentRequests();
    if (!mounted) return;
    result.when(
      success: (items) => setState(() {
        _items = items;
        _loading = false;
      }),
      failure: (error) => setState(() {
        _error = UserErrorMessage.from(error);
        _loading = false;
      }),
    );
  }

  Future<void> _approve(PaymentRequest request) async {
    setState(() => _actingId = request.id);
    try {
      final businessId = request.businessId;
      if (businessId != null) {
        final policyResult = await widget.kidsRepository.reservationPolicy(
          businessId,
        );
        ReservationPolicy? policy;
        Object? policyError;
        policyResult.when(
          success: (value) => policy = value,
          failure: (error) => policyError = error,
        );
        if (policyError != null) throw policyError!;
        if (policy?.acceptanceRequired == true) {
          final accepted = await _confirmPolicy(policy!);
          if (accepted != true) return;
          final acceptance = await widget.masterRepository
              .acceptReservationPolicy(
                AcceptReservationPolicyCommand(
                  paymentRequestId: request.id,
                  commerceId: businessId,
                  policyVersion: policy!.version,
                  idempotencyKey: IdempotencyKey.generate('policy'),
                ),
              );
          Object? acceptanceError;
          acceptance.when(
            success: (_) {},
            failure: (error) => acceptanceError = error,
          );
          if (acceptanceError != null) throw acceptanceError!;
        }
      }

      final result = await widget.masterRepository.approvePaymentRequest(
        request.id,
      );
      if (!mounted) return;
      Object? approvalError;
      PaymentTokenIssued? issued;
      result.when(
        success: (value) => issued = value,
        failure: (error) => approvalError = error,
      );
      if (approvalError != null) throw approvalError!;
      if (issued != null) await _showIssuedSecret(issued!);
      await _load();
    } catch (error) {
      if (mounted) {
        setState(() => _error = UserErrorMessage.from(error));
      }
    } finally {
      if (mounted) setState(() => _actingId = null);
    }
  }

  Future<bool?> _confirmPolicy(ReservationPolicy policy) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Política del comercio · v${policy.version}'),
        content: SingleChildScrollView(child: Text(policy.terms)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Aceptar y continuar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showIssuedSecret(PaymentTokenIssued issued) {
    if (!issued.secretShown) {
      return showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Solicitud aprobada'),
          content: const Text(
            'La credencial ya había sido emitida y no puede recuperarse.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    }
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _KidsAuthTokenDialog(issued: issued),
    );
  }

  Future<void> _reject(PaymentRequest request) async {
    final controller = TextEditingController();
    try {
      final reason = await showDialog<String>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: true,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Rechazar solicitud'),
            content: TextField(
              controller: controller,
              maxLength: 500,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Motivo'),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.of(dialogContext, rootNavigator: true).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(
                    dialogContext,
                    rootNavigator: true,
                  ).pop(controller.text.trim());
                },
                child: const Text('Rechazar'),
              ),
            ],
          );
        },
      );
      if (reason == null || !mounted) return;
      if (reason.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Escribe un motivo para rechazar.')),
        );
        return;
      }
      setState(() => _actingId = request.id);
      final result = await widget.masterRepository.rejectPaymentRequest(
        request.id,
        reason: reason,
      );
      if (!mounted) return;
      result.when(
        success: (_) {
          setState(() => _error = null);
          _load();
        },
        failure: (error) =>
            setState(() => _error = UserErrorMessage.from(error)),
      );
      if (mounted) setState(() => _actingId = null);
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Solicitudes Pinduck')),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? ListView(
              children: const [
                SizedBox(height: 240),
                Center(child: CircularProgressIndicator()),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => setState(() => _error = null),
                              child: const Text('Cerrar'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (_items.isEmpty)
                  const ListTile(
                    leading: Icon(Icons.inbox_outlined),
                    title: Text('No hay solicitudes pendientes'),
                  ),
                for (final item in _items)
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.requesterName ?? 'Cuenta Kids',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            '${item.currency} ${item.amount.toStringAsFixed(0)}',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          if (item.description?.isNotEmpty == true)
                            Text(item.description!),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  onPressed: _actingId == null
                                      ? () => _approve(item)
                                      : null,
                                  child: const Text('Aprobar'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _actingId == null
                                      ? () => _reject(item)
                                      : null,
                                  child: const Text('Rechazar'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );
}

class _KidsAuthTokenDialog extends StatefulWidget {
  const _KidsAuthTokenDialog({required this.issued});

  final PaymentTokenIssued issued;

  @override
  State<_KidsAuthTokenDialog> createState() => _KidsAuthTokenDialogState();
}

class _KidsAuthTokenDialogState extends State<_KidsAuthTokenDialog> {
  Timer? _ticker;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final remaining = widget.issued.expiresAt.difference(
      DateTime.now().toUtc(),
    );
    setState(
      () => _remaining = remaining.isNegative ? Duration.zero : remaining,
    );
    if (remaining.isNegative) {
      _ticker?.cancel();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final issued = widget.issued;
    final qr = issued.displayQrPayload;
    final minutes = _remaining.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final seconds = _remaining.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    return AlertDialog(
      icon: const Icon(Icons.key_outlined),
      title: const Text('Token de 3 minutos'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Muéstralo en el comercio. No se volverá a mostrar.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              '$minutes:$seconds',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            if (issued.pin?.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              Text(
                issued.pin!,
                style: Theme.of(context).textTheme.displaySmall,
              ),
            ],
            if (qr != null) ...[
              const SizedBox(height: 16),
              CiervoQrView(data: qr, size: 180),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Ocultar definitivamente'),
        ),
      ],
    );
  }
}
