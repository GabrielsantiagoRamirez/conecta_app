import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/insufficient_balance_dialog.dart';
import '../../../loyalty/loyalty_purchase_helper.dart';
import '../../../receipts/presentation/pages/receipts_page.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../data/qr_scan_repository.dart';
import '../../domain/entities/qr_scan_models.dart';
import '../bloc/qr_hub_bloc.dart';

class QrMerchantPayPage extends StatelessWidget {
  const QrMerchantPayPage({required this.token, super.key});

  final String token;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => QrMerchantPayBloc(
        getIt<QrScanRepository>(),
        wallet: getIt<WalletRepository>(),
      )..add(QrMerchantPayLoadRequested(token)),
      child: _QrMerchantPayView(token: token),
    );
  }
}

class _QrMerchantPayView extends StatelessWidget {
  const _QrMerchantPayView({required this.token});

  final String token;

  Future<void> _pay(BuildContext context) async {
    final state = context.read<QrMerchantPayBloc>().state;
    final card = state.selectedCard;
    if (card == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona una tarjeta wallet.')),
      );
      return;
    }
    final key = 'qr-pay-$token-${DateTime.now().microsecondsSinceEpoch}';
    final payment = await context.read<QrMerchantPayBloc>().runFor<QrPaymentResult?>(
      QrMerchantPayWalletRequested(
        token: token,
        walletCardId: card.id,
        idempotencyKey: key,
      ),
    );
    if (!context.mounted) return;
    if (payment == null) {
      final failure = context.read<QrMerchantPayBloc>().state.failure;
      if (failure == null || !context.mounted) return;
      final message = UserErrorMessage.from(failure);
      if (message.toLowerCase().contains('saldo')) {
        await showInsufficientBalanceDialog(context);
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pago realizado correctamente.')),
    );
    final details = context.read<QrMerchantPayBloc>().state.details;
    if (details == null || !context.mounted) return;
    await processLoyaltyAfterPurchase(
      context,
      amount: payment.amount ?? details.amount,
      businessId: details.businessId,
      paymentIntentId: payment.paymentIntentId,
    );
    final receiptId = payment.receiptLookupId;
    if (receiptId != null && receiptId.isNotEmpty && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReceiptDetailPage(id: receiptId),
        ),
      );
    }
    if (context.mounted) Navigator.of(context).pop(true);
  }

  Future<void> _payWithMercadoPago(BuildContext context) async {
    final key = 'qr-mp-$token-${DateTime.now().microsecondsSinceEpoch}';
    final payment = await context
        .read<QrMerchantPayBloc>()
        .runFor<QrPaymentResult?>(
          QrMerchantPayMercadoPagoRequested(token: token, idempotencyKey: key),
        );
    if (!context.mounted) return;
    if (payment != null) {
      final url = payment.checkoutUrl;
      if (url != null && url.isNotEmpty) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
      if (context.mounted) Navigator.of(context).pop(true);
      return;
    }
    final failure = context.read<QrMerchantPayBloc>().state.failure;
    if (failure == null || !context.mounted) return;
    if (UserErrorMessage.isCrossBorderError(failure)) {
      await _offerWalletFallback(context, failure);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(UserErrorMessage.from(failure))));
    }
  }

  Future<void> _offerWalletFallback(BuildContext context, Object error) async {
    final useWallet = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.public_off_outlined),
        title: const Text('Pago no disponible con Mercado Pago'),
        content: Text(
          '${UserErrorMessage.from(error)}\n\n¿Quieres pagar con tu saldo Trans Conecta?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Pagar con saldo Trans Conecta'),
          ),
        ],
      ),
    );
    if (useWallet == true && context.mounted) {
      await _pay(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<QrMerchantPayBloc, QrMerchantPayState>(
      builder: (context, state) {
        final details = state.details;
        if (state.status == QrMerchantPayStatus.initial ||
            state.status == QrMerchantPayStatus.loading) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (details == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Pagar comercio')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(state.errorMessage ?? 'No pudimos cargar el pago.'),
              ),
            ),
          );
        }
        if (!details.canPay) {
          return Scaffold(
            appBar: AppBar(title: const Text('Pagar comercio')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  details.isExpired
                      ? 'Este QR de pago expiro.'
                      : 'Este QR ya fue utilizado o no esta disponible.',
                ),
              ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Pagar comercio')),
          body: AbsorbPointer(
            absorbing: state.paying,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: CiervoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.storefront_outlined),
                      title: Text(details.businessName),
                      subtitle: Text(details.description ?? 'Pago en comercio'),
                    ),
                    const Divider(),
                    Text(
                      '${details.amount.toStringAsFixed(0)} ${details.currency}',
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    if (details.expiresAt != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Expira: ${details.expiresAt!.toLocal().toString().substring(0, 16)}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    DropdownButtonFormField<WalletCard>(
                      value: state.selectedCard,
                      decoration: const InputDecoration(
                        labelText: 'Tarjeta wallet',
                      ),
                      items: state.cards
                          .map(
                            (card) => DropdownMenuItem(
                              value: card,
                              child: Text(
                                '${card.name} · ${card.balance.toStringAsFixed(0)} ${card.currency}',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: state.paying
                          ? null
                          : (value) {
                              if (value == null) return;
                              context.read<QrMerchantPayBloc>().add(
                                QrMerchantPayCardSelected(value.id),
                              );
                            },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    CiervoButton(
                      label: state.paying ? 'Procesando' : 'Pagar con wallet',
                      icon: Icons.payments_outlined,
                      state: state.paying
                          ? CiervoButtonState.loading
                          : CiervoButtonState.normal,
                      onPressed: () => _pay(context),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoButton(
                      label: 'Pagar con Mercado Pago',
                      icon: Icons.account_balance_wallet_outlined,
                      variant: CiervoButtonVariant.secondary,
                      onPressed: state.paying
                          ? null
                          : () => _payWithMercadoPago(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
