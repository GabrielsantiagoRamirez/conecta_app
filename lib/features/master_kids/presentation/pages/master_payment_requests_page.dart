import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../shared/widgets/ciervo_qr_view.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';
import '../bloc/master_payment_requests_bloc.dart';

class MasterPaymentRequestsPage extends StatelessWidget {
  const MasterPaymentRequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MasterPaymentRequestsBloc(
        getIt<MasterKidsRepository>(),
        getIt<KidsRepository>(),
      )..add(const MasterPaymentRequestsStarted()),
      child: const _MasterPaymentRequestsView(),
    );
  }
}

class _MasterPaymentRequestsView extends StatelessWidget {
  const _MasterPaymentRequestsView();

  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<MasterPaymentRequestsBloc>();
    final done = bloc.stream.firstWhere((state) => !state.loading);
    bloc.add(const MasterPaymentRequestsStarted());
    await done;
  }

  Future<bool?> _confirmPolicy(BuildContext context, ReservationPolicy policy) {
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

  Future<void> _showIssuedSecret(
    BuildContext context,
    PaymentTokenIssued issued,
  ) {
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

  Future<void> _reject(BuildContext context, PaymentRequest request) async {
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
      if (reason == null || !context.mounted) return;
      if (reason.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Escribe un motivo para rechazar.')),
        );
        return;
      }
      context.read<MasterPaymentRequestsBloc>().add(
        MasterPaymentRequestsRejectRequested(id: request.id, reason: reason),
      );
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<MasterPaymentRequestsBloc, MasterPaymentRequestsState>(
          listenWhen: (previous, current) =>
              previous.policyNonce != current.policyNonce,
          listener: (context, state) async {
            final policy = state.pendingPolicy;
            final request = state.pendingRequest;
            if (policy == null || request == null) return;
            final accepted = await _confirmPolicy(context, policy);
            if (!context.mounted) return;
            final bloc = context.read<MasterPaymentRequestsBloc>();
            if (accepted == true) {
              bloc.add(const MasterPaymentRequestsPolicyAccepted());
            } else {
              bloc.add(const MasterPaymentRequestsPolicyDeclined());
            }
          },
        ),
        BlocListener<MasterPaymentRequestsBloc, MasterPaymentRequestsState>(
          listenWhen: (previous, current) =>
              previous.issuedNonce != current.issuedNonce,
          listener: (context, state) {
            final issued = state.issued;
            if (issued == null) return;
            _showIssuedSecret(context, issued);
          },
        ),
      ],
      child: BlocBuilder<MasterPaymentRequestsBloc, MasterPaymentRequestsState>(
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: const Text('Solicitudes Pindunk')),
          body: RefreshIndicator(
            onRefresh: () => _refresh(context),
            child: state.loading
                ? ListView(
                    children: const [
                      SizedBox(height: 240),
                      Center(child: CircularProgressIndicator()),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (state.error != null)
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
                                      state.error!,
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onErrorContainer,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => context
                                        .read<MasterPaymentRequestsBloc>()
                                        .add(
                                          const MasterPaymentRequestsErrorDismissed(),
                                        ),
                                    child: const Text('Cerrar'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (state.items.isEmpty)
                        const ListTile(
                          leading: Icon(Icons.inbox_outlined),
                          title: Text('No hay solicitudes pendientes'),
                        ),
                      for (final item in state.items)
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
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                Text(
                                  '${item.currency} ${item.amount.toStringAsFixed(0)}',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineSmall,
                                ),
                                if (item.description?.isNotEmpty == true)
                                  Text(item.description!),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: state.actingId == null
                                            ? () => context
                                                  .read<
                                                    MasterPaymentRequestsBloc
                                                  >()
                                                  .add(
                                                    MasterPaymentRequestsApproveRequested(
                                                      item,
                                                    ),
                                                  )
                                            : null,
                                        child: const Text('Aprobar'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: state.actingId == null
                                            ? () => _reject(context, item)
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
        ),
      ),
    );
  }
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
