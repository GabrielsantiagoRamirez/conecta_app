import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/entities/pending_parent_payment.dart';
import '../../domain/repositories/family_payments_repository.dart';
import '../bloc/parent_payment_approval_bloc.dart';

class ParentPaymentApprovalPage extends StatelessWidget {
  const ParentPaymentApprovalPage({required this.paymentId, super.key});

  final String paymentId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ParentPaymentApprovalBloc(
        getIt<FamilyPaymentsRepository>(),
        paymentId,
      )..add(const ParentPaymentApprovalLoad()),
      child: const _ParentPaymentApprovalView(),
    );
  }
}

class _ParentPaymentApprovalView extends StatefulWidget {
  const _ParentPaymentApprovalView();

  @override
  State<_ParentPaymentApprovalView> createState() =>
      _ParentPaymentApprovalViewState();
}

class _ParentPaymentApprovalViewState
    extends State<_ParentPaymentApprovalView> {
  int _seenNotice = 0;

  void _onState(ParentPaymentApprovalState state) {
    if (state.noticeNonce == _seenNotice) return;
    _seenNotice = state.noticeNonce;
    final notice = state.notice;
    if (notice != null && notice.isNotEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(notice)));
    }
    if (state.completed) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Rechazar pago'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Rechazar'),
            ),
          ],
        );
      },
    );
    if (reason == null || !mounted) return;
    final trimmed = reason.trim();
    context.read<ParentPaymentApprovalBloc>().add(
      ParentPaymentApprovalRejectRequested(
        reason: trimmed.isEmpty ? null : trimmed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ParentPaymentApprovalBloc, ParentPaymentApprovalState>(
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        final loading =
            state.status == ParentPaymentApprovalStatus.initial ||
            state.status == ParentPaymentApprovalStatus.loading;
        final payment = state.payment;
        final acting = state.acting;
        return Scaffold(
          appBar: AppBar(title: const Text('Aprobar pago')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 4),
                )
              : state.status == ParentPaymentApprovalStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar la solicitud',
                    description: state.errorMessage ?? '',
                    onRetry: () => context
                        .read<ParentPaymentApprovalBloc>()
                        .add(const ParentPaymentApprovalLoad()),
                  ),
                )
              : payment == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: pagePaddingOf(context),
                  child: Column(
                    children: [
                      Expanded(child: _paymentCard(context, payment)),
                      const SizedBox(height: AppSpacing.lg),
                      CiervoButton(
                        label: acting ? 'Procesando...' : 'Aprobar',
                        icon: Icons.check_circle_outline,
                        state: acting
                            ? CiervoButtonState.loading
                            : CiervoButtonState.normal,
                        onPressed: acting
                            ? null
                            : () => context.read<ParentPaymentApprovalBloc>().add(
                                const ParentPaymentApprovalApproveRequested(),
                              ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      CiervoButton(
                        label: 'Rechazar',
                        icon: Icons.cancel_outlined,
                        variant: CiervoButtonVariant.danger,
                        onPressed: acting ? null : _reject,
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _paymentCard(BuildContext context, PendingParentPayment payment) {
    return CiervoCard(
      child: Column(
        children: [
          CircleAvatar(
            radius: 42,
            backgroundImage: payment.kidPhotoUrl != null
                ? CachedNetworkImageProvider(payment.kidPhotoUrl!)
                : null,
            child: payment.kidPhotoUrl == null
                ? const Icon(Icons.child_care, size: 36)
                : null,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            payment.kidName,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          _infoRow('Comercio', payment.merchantName),
          if (payment.city != null) _infoRow('Ciudad', payment.city!),
          _infoRow(
            'Monto',
            '${payment.currency} ${payment.amount.toStringAsFixed(0)}',
          ),
          if (payment.requestedAt != null)
            _infoRow('Hora', payment.requestedAt.toString()),
          _infoRow(
            'Fuente',
            DisplayLabels.familyFundingSource(payment.fundingSource),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
