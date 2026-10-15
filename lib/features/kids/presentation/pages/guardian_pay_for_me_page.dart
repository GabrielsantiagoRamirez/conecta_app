import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/pay_for_me_labels.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../exchange/data/exchange_rate_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../domain/repositories/kids_repository.dart';
import '../bloc/guardian_pay_for_me_bloc.dart';

class GuardianPayForMePage extends StatelessWidget {
  const GuardianPayForMePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GuardianPayForMeBloc(
        getIt<KidsRepository>(),
        getIt<ProfileRepository>(),
        getIt<ExchangeRateRepository>(),
      )..add(GuardianPayForMeStarted()),
      child: const _GuardianPayForMeView(),
    );
  }
}

class _GuardianPayForMeView extends StatelessWidget {
  const _GuardianPayForMeView();

  int _requestId(Map item) {
    final raw = item['requestId'] ?? item['id'];
    if (raw is int) return raw;
    return int.tryParse('$raw') ?? 0;
  }

  bool _isPending(Map item) {
    final status = '${item['status'] ?? item['requestStatus'] ?? ''}'
        .toLowerCase();
    return status == '1' || status.contains('pending');
  }

  String _requestCurrency(Map item) {
    final raw = '${item['currency'] ?? item['Currency'] ?? ''}'
        .trim()
        .toUpperCase();
    if (raw.isNotEmpty) return raw;
    final country = '${item['country'] ?? item['countryCode'] ?? ''}'
        .trim()
        .toUpperCase();
    if (country.isNotEmpty) {
      return CountryRegistration.currencyForCountry(country);
    }
    return 'COP';
  }

  double _num(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  Future<void> _showIssuedSecret(
    BuildContext context,
    Map<String, dynamic> data,
  ) async {
    final token = '${data['token'] ?? ''}';
    final pin = '${data['pin'] ?? ''}';
    final expiresAt = DateTime.tryParse(
      '${data['expiresAt'] ?? ''}',
    )?.toLocal();
    final qrPayload = '${data['qrPayload'] ?? ''}'.trim();
    final qrData = qrPayload.isNotEmpty
        ? qrPayload
        : (token.isNotEmpty ? 'ciervo://kids-auth/$token' : '');
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.key_outlined),
        title: const Text('Autorización 3 minutos'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Muéstralo al comercio ahora. Vence en 3 minutos y es de un solo uso.',
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'PIN: $pin',
                textAlign: TextAlign.center,
                style: Theme.of(dialogContext).textTheme.headlineMedium,
              ),
              if (qrData.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Center(child: QrImageView(data: qrData, size: 180)),
              ],
              if (token.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  token,
                  textAlign: TextAlign.center,
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
              if (expiresAt != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Expira: ${expiresAt.hour.toString().padLeft(2, '0')}:'
                  '${expiresAt.minute.toString().padLeft(2, '0')}:'
                  '${expiresAt.second.toString().padLeft(2, '0')}',
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Entendido, ocultar'),
          ),
        ],
      ),
    );
  }

  Future<void> _reject(BuildContext context, int id) async {
    if (id <= 0) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Rechazar solicitud'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
            maxLines: 2,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Rechazar'),
            ),
          ],
        );
      },
    );
    if (reason == null || !context.mounted) return;
    context.read<GuardianPayForMeBloc>().add(
      GuardianPayForMeReject(id, reason: reason.isEmpty ? null : reason),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<GuardianPayForMeBloc, GuardianPayForMeState>(
      listenWhen: (previous, current) => previous.effectId != current.effectId,
      listener: (context, state) async {
        final effect = state.effect;
        if (effect is GuardianPayForMeSecretIssued) {
          await _showIssuedSecret(context, effect.data);
          return;
        }
        if (effect is GuardianPayForMeMessage) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(effect.message)));
        }
      },
      builder: (context, state) {
        final loading =
            state.status == GuardianPayForMeStatus.initial ||
            state.status == GuardianPayForMeStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Solicitudes de pago')),
          body: RefreshIndicator(
            onRefresh: () => context.read<GuardianPayForMeBloc>().run(
              GuardianPayForMeStarted(),
            ),
            child: loading
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [CiervoLoadingState(itemCount: 4)],
                  )
                : state.status == GuardianPayForMeStatus.failure
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      Text(
                        state.errorMessage ?? 'No pudimos cargar las solicitudes.',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: () => context.read<GuardianPayForMeBloc>().add(
                          GuardianPayForMeStarted(),
                        ),
                        child: const Text('Reintentar'),
                      ),
                    ],
                  )
                : state.items.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      CiervoEmptyState(
                        title: 'Sin solicitudes',
                        description:
                            'Cuando un menor pida dinero, podrás aprobarlo aquí.',
                        icon: Icons.family_restroom_outlined,
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: state.items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final raw = state.items[index];
                      if (raw is! Map) return const SizedBox.shrink();
                      final item = Map<String, dynamic>.from(raw);
                      final status =
                          '${item['status'] ?? item['requestStatus'] ?? ''}';
                      final color = PayForMeLabels.statusColor(context, status);
                      final id = _requestId(item);
                      final pending = _isPending(item);
                      final busy = state.actingOnId == id;
                      final amount = _num(item['amount']);
                      final requestCurrency = _requestCurrency(item);
                      final preview = state.previews[index];

                      return CiervoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item['childName'] ?? item['requesterName'] ?? 'Menor'} · '
                              '${item['businessName'] ?? item['description'] ?? 'Solicitud Pindunk'}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '$requestCurrency ${amount.toStringAsFixed(0)}',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            if (preview != null)
                              _DebitLine(
                                preview: preview,
                                tutorCurrency: state.tutorCurrency,
                              ),
                            if (item['description'] != null)
                              Text('${item['description']}'),
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                PayForMeLabels.statusLabel(status),
                                style: TextStyle(color: color),
                              ),
                            ),
                            if (pending) ...[
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                children: [
                                  Expanded(
                                    child: CiervoButton(
                                      label: busy ? '...' : 'Aprobar',
                                      icon: Icons.check,
                                      onPressed: busy
                                          ? null
                                          : () => context
                                                .read<GuardianPayForMeBloc>()
                                                .add(GuardianPayForMeApprove(id)),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: busy
                                          ? null
                                          : () => _reject(context, id),
                                      icon: const Icon(Icons.close),
                                      label: const Text('Rechazar'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

class _DebitLine extends StatelessWidget {
  const _DebitLine({required this.preview, required this.tutorCurrency});

  final PayForMeDebitPreview preview;
  final String tutorCurrency;

  @override
  Widget build(BuildContext context) {
    if (preview.loading) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Text(
          'Calculando equivalente en $tutorCurrency...',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    final line = preview.line;
    if (line == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        line,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
