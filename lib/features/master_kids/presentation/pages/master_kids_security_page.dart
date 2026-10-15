import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';
import '../bloc/master_kids_security_bloc.dart';

typedef AuditExportHandler = Future<void> Function(AuditExport export);

class MasterKidsSecurityPage extends StatelessWidget {
  const MasterKidsSecurityPage({required this.kidId, this.onExport, super.key});

  final int kidId;
  final AuditExportHandler? onExport;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          MasterKidsSecurityBloc(getIt<MasterKidsRepository>(), kidId)
            ..add(const MasterKidsSecurityStarted()),
      child: _MasterKidsSecurityView(onExport: onExport),
    );
  }
}

class _MasterKidsSecurityView extends StatelessWidget {
  const _MasterKidsSecurityView({this.onExport});

  final AuditExportHandler? onExport;

  Future<void> _securityAction(BuildContext context, bool block) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          block ? 'Bloquear operaciones' : 'Desbloquear (solo tutor principal)',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              block
                  ? 'Se bloquearán todas las operaciones del menor.'
                  : 'Solo el administrador principal puede desbloquear. Un secundario recibe 403.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(labelText: 'Motivo'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    final reason = reasonController.text.trim().isEmpty
        ? (block ? 'Bloqueo manual' : 'Desbloqueo tutor principal')
        : reasonController.text.trim();
    reasonController.dispose();
    if (confirmed != true || !context.mounted) return;
    context.read<MasterKidsSecurityBloc>().add(
      MasterKidsSecurityActionRequested(
        block
            ? MasterKidsSecurityAction.block
            : MasterKidsSecurityAction.unblock,
        reason: reason,
      ),
    );
  }

  Future<void> _resetAttempts(BuildContext context) async {
    if (!await _confirm(
      context,
      'Restablecer intentos',
      'El contador y registro operativo de intentos se restablecerá. ¿Continuar?',
    )) {
      return;
    }
    if (!context.mounted) return;
    context.read<MasterKidsSecurityBloc>().add(
      const MasterKidsSecurityActionRequested(MasterKidsSecurityAction.reset),
    );
  }

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ) ??
      false;

  void _goToAuditPage(BuildContext context, int page) {
    context.read<MasterKidsSecurityBloc>().add(
      MasterKidsSecurityStarted(page: page),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: BlocConsumer<MasterKidsSecurityBloc, MasterKidsSecurityState>(
        listenWhen: (previous, current) =>
            previous.exportNonce != current.exportNonce,
        listener: (context, state) async {
          final export = state.export;
          final handler = onExport;
          try {
            if (export != null && handler != null) await handler(export);
          } finally {
            if (context.mounted) {
              context.read<MasterKidsSecurityBloc>().add(
                const MasterKidsSecurityExportFinished(),
              );
            }
          }
        },
        builder: (context, state) {
          final busy = state.busy;
          return Scaffold(
            appBar: AppBar(
              title: const Text('Seguridad Kids'),
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Dashboard'),
                  Tab(text: 'Intentos'),
                  Tab(text: 'Auditoría'),
                ],
              ),
              actions: [
                IconButton(
                  onPressed: busy
                      ? null
                      : () => context.read<MasterKidsSecurityBloc>().add(
                          const MasterKidsSecurityStarted(),
                        ),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            body: Column(
              children: [
                if (busy) const LinearProgressIndicator(),
                if (state.error != null)
                  MaterialBanner(
                    content: Text(state.error!),
                    actions: [
                      TextButton(
                        onPressed: () => context
                            .read<MasterKidsSecurityBloc>()
                            .add(const MasterKidsSecurityErrorDismissed()),
                        child: const Text('Cerrar'),
                      ),
                    ],
                  ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _DashboardTab(
                        dashboard: state.dashboard,
                        status: state.status,
                        onBlock: busy
                            ? null
                            : () => _securityAction(context, true),
                        onUnblock: busy
                            ? null
                            : () => _securityAction(context, false),
                      ),
                      _AttemptsTab(
                        attempts: state.attempts,
                        onReset: busy ? null : () => _resetAttempts(context),
                      ),
                      _AuditTab(
                        audit: state.audit,
                        onExport: busy || onExport == null
                            ? null
                            : () => context.read<MasterKidsSecurityBloc>().add(
                                const MasterKidsSecurityActionRequested(
                                  MasterKidsSecurityAction.export,
                                ),
                              ),
                        onPrevious: busy || state.auditPage <= 1
                            ? null
                            : () =>
                                  _goToAuditPage(context, state.auditPage - 1),
                        onNext:
                            busy ||
                                state.audit == null ||
                                state.auditPage *
                                        MasterKidsSecurityBloc.pageSize >=
                                    state.audit!.total
                            ? null
                            : () =>
                                  _goToAuditPage(context, state.auditPage + 1),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({
    required this.dashboard,
    required this.status,
    required this.onBlock,
    required this.onUnblock,
  });
  final MasterDashboard? dashboard;
  final KidsShieldSecurityStatus? status;
  final VoidCallback? onBlock;
  final VoidCallback? onUnblock;

  @override
  Widget build(BuildContext context) {
    final value = dashboard;
    if (value == null) return const Center(child: Text('Sin datos'));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '${value.availableBalance} ${value.currency}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        if (status != null)
          Card(
            color: status!.locked
                ? Theme.of(context).colorScheme.errorContainer
                : null,
            child: ListTile(
              title: Text(
                status!.locked
                    ? 'LOCK_SECURITY — cuenta bloqueada'
                    : 'Shield ${status!.attempts}/${status!.maxAttempts}',
              ),
              subtitle: Text(
                status!.reason?.trim().isNotEmpty == true
                    ? status!.reason!
                    : 'Desbloqueo solo con el tutor principal.',
              ),
            ),
          ),
        ListTile(
          title: const Text('Solicitudes pendientes'),
          trailing: Text('${value.pendingRequests}'),
        ),
        ListTile(
          title: const Text('Solicitudes aprobadas'),
          trailing: Text('${value.approvedRequests}'),
        ),
        ListTile(
          title: const Text('Solicitudes rechazadas'),
          trailing: Text('${value.rejectedRequests}'),
        ),
        ListTile(
          title: const Text('Intentos de pago'),
          trailing: Text('${value.paymentAttempts}'),
        ),
        ListTile(
          title: const Text('Intentos restrictivos'),
          trailing: Text('${value.restrictiveAttempts}'),
        ),
        ListTile(
          title: const Text('Cuentas bloqueadas'),
          trailing: Text('${value.blockedAccounts}'),
        ),
        if (value.averageApprovalMinutes != null)
          ListTile(
            title: const Text('Tiempo promedio de aprobación'),
            trailing: Text(
              '${value.averageApprovalMinutes!.toStringAsFixed(1)} min',
            ),
          ),
        _DashboardList(
          title: 'Comercios frecuentes',
          values: value.frequentBusinesses,
        ),
        _DashboardList(
          title: 'Ubicaciones autorizadas',
          values: value.authorizedLocations,
        ),
        _DashboardList(title: 'Alertas', values: value.alerts),
        _DashboardList(
          title: 'Gasto por categoría',
          values: value.spendByCategory,
        ),
        ListTile(
          title: const Text('Actualizado'),
          trailing: Text(value.generatedAt.toLocal().toString()),
        ),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonal(
                onPressed: onBlock,
                child: const Text('Bloquear todo'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: onUnblock,
                child: const Text('Desbloquear'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DashboardList extends StatelessWidget {
  const _DashboardList({required this.title, required this.values});
  final String title;
  final List<Map<String, dynamic>> values;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      title: Text(title),
      children: [
        for (final value in values)
          ListTile(
            title: Text(
              value['name']?.toString() ??
                  value['label']?.toString() ??
                  value['title']?.toString() ??
                  'Detalle',
            ),
            trailing: Text(
              value['amount']?.toString() ??
                  value['count']?.toString() ??
                  value['value']?.toString() ??
                  '',
            ),
          ),
      ],
    );
  }
}

class _AttemptsTab extends StatelessWidget {
  const _AttemptsTab({required this.attempts, required this.onReset});
  final List<SecurityAttempt>? attempts;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final values = attempts;
    if (values == null) return const Center(child: Text('Sin datos'));
    return ListView(
      children: [
        ListTile(
          title: const Text('Intentos registrados'),
          trailing: TextButton(
            onPressed: onReset,
            child: const Text('Restablecer'),
          ),
        ),
        if (values.isEmpty)
          const ListTile(title: Text('No hay intentos'))
        else
          for (final item in values)
            ListTile(
              leading: Icon(
                item.restrictive ? Icons.gpp_bad : Icons.info_outline,
              ),
              title: Text(item.attemptType),
              subtitle: Text(
                item.reasonCode ?? item.createdAt.toLocal().toString(),
              ),
            ),
      ],
    );
  }
}

class _AuditTab extends StatelessWidget {
  const _AuditTab({
    required this.audit,
    required this.onExport,
    required this.onPrevious,
    required this.onNext,
  });
  final KidAuditPage? audit;
  final VoidCallback? onExport;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final value = audit;
    if (value == null) return const Center(child: Text('Sin datos'));
    return ListView(
      children: [
        ListTile(
          title: Text('${value.total} eventos'),
          trailing: TextButton.icon(
            onPressed: onExport,
            icon: const Icon(Icons.download),
            label: const Text('CSV'),
          ),
        ),
        if (value.items.isEmpty)
          const ListTile(title: Text('No hay eventos'))
        else
          for (final item in value.items)
            ListTile(
              title: Text(item.action),
              subtitle: Text(
                item.detail ?? item.createdAt.toLocal().toString(),
              ),
              trailing: item.correlationId == null
                  ? null
                  : Tooltip(
                      message: item.correlationId!,
                      child: const Icon(Icons.tag),
                    ),
            ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: 'Página anterior',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left),
            ),
            Text(
              'Página ${value.page} de '
              '${(value.total / value.pageSize).ceil().clamp(1, 1 << 20)}',
            ),
            IconButton(
              tooltip: 'Página siguiente',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }
}
