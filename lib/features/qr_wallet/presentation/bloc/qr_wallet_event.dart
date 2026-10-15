import 'dart:async';

import '../../domain/entities/ciervo_qr_item.dart';

sealed class QrWalletEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class QrWalletLoadRequested extends QrWalletEvent {}

final class QrWalletRefreshItemRequested extends QrWalletEvent {
  QrWalletRefreshItemRequested(this.item);

  final CiervoQrItem item;
}

final class QrWalletRedeemRequested extends QrWalletEvent {
  QrWalletRedeemRequested(this.item);

  final CiervoQrItem item;
}

final class QrWalletDetailConsumed extends QrWalletEvent {}
