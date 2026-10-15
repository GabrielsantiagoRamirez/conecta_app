import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/ciervo_share.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../../shared/widgets/ciervo_payment_receipt.dart';
import '../../../receipts/domain/entities/action_confirmation.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/repositories/receipts_repository.dart';
import '../../../financial_history/presentation/utils/receipt_share_text.dart';
import '../bloc/receipts_bloc.dart';
import '../bloc/receipts_state.dart';

class ReceiptsPage extends StatelessWidget {
  const ReceiptsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ReceiptsBloc(getIt<ReceiptsRepository>())..add(const ReceiptsLoad()),
      child: const _ReceiptsView(),
    );
  }
}

class _ReceiptsView extends StatelessWidget {
  const _ReceiptsView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recibos')),
      body: BlocBuilder<ReceiptsBloc, ReceiptsState>(
        builder: (context, state) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: switch (state.status) {
              ReceiptsStatus.initial ||
              ReceiptsStatus.loading => const CiervoLoadingState(),
              ReceiptsStatus.empty => const CiervoEmptyState(
                title: 'Sin recibos',
                description: 'Tus recibos apareceran aqui.',
                icon: Icons.receipt_long_outlined,
              ),
              ReceiptsStatus.failure => CiervoErrorState(
                title: 'No pudimos cargar recibos',
                description: state.errorMessage ?? 'Intenta nuevamente.',
                onRetry: () =>
                    context.read<ReceiptsBloc>().add(const ReceiptsLoad()),
              ),
              ReceiptsStatus.loaded => ListView.separated(
                itemCount: state.receipts.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) =>
                    _ReceiptTile(receipt: state.receipts[index]),
              ),
            },
          );
        },
      ),
    );
  }
}

class _ReceiptTile extends StatelessWidget {
  const _ReceiptTile({required this.receipt});
  final Receipt receipt;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReceiptDetailPage(id: receipt.id),
        ),
      ),
      child: CiervoCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            const Icon(Icons.receipt_long_outlined),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                receipt.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${receipt.currency} ${receipt.amount.toStringAsFixed(0)}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  DisplayLabels.receiptStatus(receipt.status),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ReceiptDetailPage extends StatelessWidget {
  const ReceiptDetailPage({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ReceiptsBloc(getIt<ReceiptsRepository>())
            ..add(ReceiptsLoadDetail(id)),
      child: BlocBuilder<ReceiptsBloc, ReceiptsState>(
        builder: (context, state) {
          final receipt = state.selected;
          return Scaffold(
            appBar: AppBar(
              title: const Text('Detalle de recibo'),
              actions: [
                if (receipt != null)
                  IconButton(
                    tooltip: 'Compartir comprobante',
                    icon: const Icon(Icons.ios_share_rounded),
                    onPressed: () => CiervoShare.shareText(
                      ReceiptShareText.fromReceipt(receipt),
                      subject: 'Comprobante CIERVO',
                    ),
                  ),
              ],
            ),
            body: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: state.status == ReceiptsStatus.loading
                  ? const CiervoLoadingState(itemCount: 2)
                  : receipt == null
                  ? const CiervoEmptyState(
                      title: 'Recibo no disponible',
                      description: 'No encontramos el detalle solicitado.',
                    )
                  : ListView(
                      children: [
                        CiervoPaymentReceipt(
                          confirmation: ActionConfirmation(
                            title: receipt.title,
                            confirmationCode: receipt.id,
                            userCiervoCode: receipt.userCiervoCode,
                            amount: receipt.amount,
                            currency: receipt.currency,
                            status: DisplayLabels.receiptStatus(receipt.status),
                            date: receipt.date?.toIso8601String(),
                            publicReceiptUrl: receipt.publicReceiptUrl,
                            shareDescription:
                                receipt.shareDescription ??
                                receipt.description ??
                                '¡Gracias por confiar en CIERVO!',
                          ),
                          referenceLabel: 'Concepto',
                          referenceValue: receipt.description ?? receipt.title,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        FilledButton.icon(
                          onPressed: () => CiervoShare.shareText(
                            ReceiptShareText.fromReceipt(receipt),
                            subject: 'Comprobante CIERVO',
                          ),
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('Compartir comprobante'),
                        ),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}
