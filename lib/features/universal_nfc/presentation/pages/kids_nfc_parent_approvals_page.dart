import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/entities/universal_nfc_payment.dart';
import '../../domain/repositories/universal_nfc_repository.dart';
import '../bloc/universal_nfc_bloc.dart';
import '../utils/nfc_payment_ui.dart';

class KidsNfcParentApprovalsPage extends StatelessWidget {
  const KidsNfcParentApprovalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidsNfcApprovalsBloc(getIt<UniversalNfcRepository>())
        ..add(KidsNfcApprovalsLoadRequested()),
      child: const _KidsNfcApprovalsView(),
    );
  }
}

class _KidsNfcApprovalsView extends StatelessWidget {
  const _KidsNfcApprovalsView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? AppColors.primary : theme.colorScheme.primary;

    return BlocConsumer<KidsNfcApprovalsBloc, KidsNfcApprovalsState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null || notice.isEmpty) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final bloc = context.read<KidsNfcApprovalsBloc>();
        return Scaffold(
          appBar: AppBar(title: const Text('Aprobaciones NFC Kids')),
          body: RefreshIndicator(
            onRefresh: () => bloc.run(KidsNfcApprovalsLoadRequested()),
            child: state.loading
                ? ListView(
                    padding: pagePaddingOf(context),
                    children: const [CiervoLoadingState(itemCount: 3)],
                  )
                : state.errorMessage != null
                ? ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      CiervoErrorState(
                        title: 'No pudimos cargar solicitudes',
                        description: state.errorMessage!,
                        onRetry: () => bloc.add(KidsNfcApprovalsLoadRequested()),
                      ),
                    ],
                  )
                : state.items.isEmpty
                ? ListView(
                    padding: pagePaddingOf(context),
                    children: const [
                      CiervoEmptyState(
                        title: 'Sin solicitudes pendientes',
                        description:
                            'Cuando tu hijo intente pagar con NFC, aparecerá aquí.',
                        icon: Icons.nfc_outlined,
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: pagePaddingOf(context),
                    itemCount: state.items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final item = state.items[index];
                      final busy = state.actionId == item.paymentIntentId;
                      return Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: maxContentWidthOf(context),
                          ),
                          child: CiervoCard(
                            showGradientOverlay: isDark,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: accent.withValues(
                                        alpha: isDark ? 0.2 : 0.15,
                                      ),
                                      child: Icon(Icons.nfc, color: accent),
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.kidName,
                                            style: theme.textTheme.titleMedium,
                                          ),
                                          Text(
                                            item.merchantName,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      NfcPaymentUi.formatMoney(
                                        item.amount,
                                        item.currency,
                                      ),
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                Row(
                                  children: [
                                    Expanded(
                                      child: CiervoButton(
                                        label: busy ? '...' : 'Autorizar',
                                        icon: Icons.check,
                                        state: busy
                                            ? CiervoButtonState.loading
                                            : CiervoButtonState.normal,
                                        onPressed: busy
                                            ? null
                                            : () => bloc.add(
                                                KidsNfcApprovalRequested(item),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: CiervoButton(
                                        label: 'Rechazar',
                                        variant: CiervoButtonVariant.secondary,
                                        icon: Icons.close,
                                        onPressed: busy
                                            ? null
                                            : () => _reject(context, item),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }

  Future<void> _reject(BuildContext context, KidsNfcParentApproval item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechazar pago NFC'),
        content: Text(
          '¿Rechazar el pago de ${item.kidName} en ${item.merchantName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    context.read<KidsNfcApprovalsBloc>().add(KidsNfcRejectionRequested(item));
  }
}
