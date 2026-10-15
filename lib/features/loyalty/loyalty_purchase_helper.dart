import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/errors/user_error_message.dart';
import '../../core/utils/display_formatters.dart';
import 'data/loyalty_repository.dart';
import 'domain/loyalty_commerce.dart';
import 'presentation/bloc/loyalty_purchase_bloc.dart';

Future<void> processLoyaltyAfterPurchase(
  BuildContext? context, {
  required double amount,
  String currency = 'COP',
  int? businessId,
  int? paymentIntentId,
  String? transactionId,
}) async {
  if (amount <= 0) return;
  final keySeed =
      paymentIntentId?.toString() ??
      transactionId ??
      '${businessId ?? 'pay'}-${amount.toStringAsFixed(2)}-${DateTime.now().millisecondsSinceEpoch}';
  if (paymentIntentId != null) {
    final remembered =
        businessId != null && loyaltyOfferContext.businessId == businessId
        ? loyaltyOfferContext.campaignId
        : null;
    final committed = await getIt<LoyaltyRepository>().commitPurchase(
      paymentIntentId: paymentIntentId,
      campaignId: remembered,
    );
    if (context == null || !context.mounted) return;
    final message = committed.when(
      success: (value) {
        loyaltyOfferContext.campaignId = null;
        if (value.rejectReason != null &&
            (value.rejectMessage ?? '').isNotEmpty) {
          return value.rejectMessage!;
        }
        if (value.cashbackGranted > 0) {
          return 'Ganaste ${DisplayFormatters.formatMoney(value.cashbackGranted, currency: currency)} de cashback';
        }
        return null;
      },
      failure: (error) => UserErrorMessage.from(error),
    );
    if (message == null || message.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    return;
  }

  final bloc = LoyaltyPurchaseBloc(getIt<LoyaltyRepository>());
  final event = LoyaltyProcessPurchase(
    idempotencyKey: 'loyalty-$keySeed',
    amount: amount,
    currency: currency,
    businessId: businessId,
    paymentIntentId: paymentIntentId,
  );
  bloc.add(event);
  final value = await event.result.future;
  await bloc.close();
  if (value == null || !value.hasRewards || context == null || !context.mounted) {
    return;
  }
  final parts = <String>[];
  if (value.pointsGenerated > 0) {
    parts.add('${value.pointsGenerated} puntos');
  }
  if (value.cashbackGenerated > 0) {
    parts.add('${value.cashbackGenerated} cashback');
  }
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text('¡Ganaste ${parts.join(' y ')}!')));
}
