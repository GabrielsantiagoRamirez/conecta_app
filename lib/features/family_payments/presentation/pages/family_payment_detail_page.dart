import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/family_payments_repository.dart';
import '../bloc/family_payment_detail_bloc.dart';

class FamilyPaymentDetailPage extends StatelessWidget {
  const FamilyPaymentDetailPage({required this.paymentId, super.key});

  final String paymentId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          FamilyPaymentDetailBloc(getIt<FamilyPaymentsRepository>(), paymentId)
            ..add(const FamilyPaymentDetailLoad()),
      child: const _FamilyPaymentDetailView(),
    );
  }
}

class _FamilyPaymentDetailView extends StatelessWidget {
  const _FamilyPaymentDetailView();

  Future<void> _load(BuildContext context) {
    final bloc = context.read<FamilyPaymentDetailBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status == FamilyPaymentDetailStatus.ready ||
          state.status == FamilyPaymentDetailStatus.failure,
    );
    bloc.add(const FamilyPaymentDetailLoad());
    return done;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FamilyPaymentDetailBloc, FamilyPaymentDetailState>(
      builder: (context, state) {
        final loading =
            state.status == FamilyPaymentDetailStatus.initial ||
            state.status == FamilyPaymentDetailStatus.loading;
        final payment = state.payment;
        return Scaffold(
          appBar: AppBar(title: const Text('Detalle del pago')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 4),
                )
              : state.status == FamilyPaymentDetailStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar el pago',
                    description: state.errorMessage ?? '',
                    onRetry: () => _load(context),
                  ),
                )
              : payment == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: () => _load(context),
                  child: ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      CiervoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              payment.merchantName,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              '${payment.currency} ${payment.amount.toStringAsFixed(0)}',
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const Divider(height: 24),
                            _row(
                              'Estado',
                              DisplayLabels.familyPaymentStatus(payment.status),
                            ),
                            _row(
                              'Fuente',
                              DisplayLabels.familyFundingSource(
                                payment.fundingSource,
                              ),
                            ),
                            if (payment.kidName != null)
                              _row('Hijo', payment.kidName!),
                            if (payment.city != null)
                              _row('Ciudad', payment.city!),
                            if (payment.createdAt != null)
                              _row('Hora', payment.createdAt.toString()),
                            if (payment.cardAlias != null)
                              _row('Tarjeta', payment.cardAlias!),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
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
