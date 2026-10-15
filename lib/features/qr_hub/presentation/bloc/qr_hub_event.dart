import 'dart:async';

import '../../../reservations/domain/entities/booking.dart';
import '../../../wallet/domain/entities/resolved_wallet_user.dart';
import '../../../payment_engine/domain/payment_engine_models.dart';
import '../../domain/entities/qr_scan_models.dart';

sealed class QrScanNavigation {
  const QrScanNavigation();
}

final class QrScanOpenPaymentEngine extends QrScanNavigation {
  const QrScanOpenPaymentEngine(this.request);

  final PaymentEngineRequest request;
}

final class QrScanOpenMerchant extends QrScanNavigation {
  const QrScanOpenMerchant(this.token);

  final String token;
}

final class QrScanOpenUser extends QrScanNavigation {
  const QrScanOpenUser(this.user);

  final ResolvedWalletUser user;
}

final class QrScanOpenPreview extends QrScanNavigation {
  const QrScanOpenPreview({required this.preview, required this.raw});

  final QrValidatePreview preview;
  final String raw;
}

final class QrScanOpenBooking extends QrScanNavigation {
  const QrScanOpenBooking(this.booking);

  final Booking booking;
}

final class QrScanOpenStore extends QrScanNavigation {
  const QrScanOpenStore(this.storeId);

  final int storeId;
}

final class QrScanShowMessage extends QrScanNavigation {
  const QrScanShowMessage(this.message);

  final String message;
}

sealed class QrHubEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class QrHubIdentityRequested extends QrHubEvent {}

final class QrHubScanRequested extends QrHubEvent {
  QrHubScanRequested(this.raw);

  final String raw;
}

sealed class QrMerchantPayEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class QrMerchantPayLoadRequested extends QrMerchantPayEvent {
  QrMerchantPayLoadRequested(this.token);

  final String token;
}

final class QrMerchantPayCardSelected extends QrMerchantPayEvent {
  QrMerchantPayCardSelected(this.cardId);

  final String cardId;
}

final class QrMerchantPayWalletRequested extends QrMerchantPayEvent {
  QrMerchantPayWalletRequested({
    required this.token,
    required this.walletCardId,
    required this.idempotencyKey,
  });

  final String token;
  final String walletCardId;
  final String idempotencyKey;
}

final class QrMerchantPayMercadoPagoRequested extends QrMerchantPayEvent {
  QrMerchantPayMercadoPagoRequested({
    required this.token,
    required this.idempotencyKey,
  });

  final String token;
  final String idempotencyKey;
}

sealed class QrPreviewEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class QrPreviewRedeemRequested extends QrPreviewEvent {
  QrPreviewRedeemRequested(this.couponId);

  final int couponId;
}
