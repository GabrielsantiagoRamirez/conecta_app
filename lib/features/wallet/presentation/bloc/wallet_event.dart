import '../../domain/entities/wallet_card.dart';

sealed class WalletEvent {
  const WalletEvent();
}

final class WalletLoad extends WalletEvent {
  const WalletLoad();
}

final class WalletSelectCard extends WalletEvent {
  const WalletSelectCard(this.card);

  final WalletCard card;
}

final class WalletSetPrimary extends WalletEvent {
  const WalletSetPrimary(this.cardId);

  final String cardId;
}

final class WalletBlock extends WalletEvent {
  const WalletBlock(this.cardId);

  final String cardId;
}

final class WalletUnblock extends WalletEvent {
  const WalletUnblock(this.cardId);

  final String cardId;
}

final class WalletDelete extends WalletEvent {
  const WalletDelete(this.cardId);

  final String cardId;
}

final class WalletPollRechargeIntent extends WalletEvent {
  const WalletPollRechargeIntent(this.intentId);

  final String intentId;
}

final class WalletSyncRechargeIntent extends WalletEvent {
  const WalletSyncRechargeIntent(this.intentId);

  final String intentId;
}

final class WalletCreateRechargeIntent extends WalletEvent {
  const WalletCreateRechargeIntent(this.cardId, this.amount, {this.currency});

  final String cardId;
  final double amount;
  final String? currency;
}

final class WalletResolveUser extends WalletEvent {
  const WalletResolveUser(this.code);

  final String code;
}

final class WalletTransfer extends WalletEvent {
  const WalletTransfer({
    required this.targetCiervoUserCode,
    required this.amount,
    required this.description,
    this.walletCardId,
    this.currency = 'COP',
  });

  final String targetCiervoUserCode;
  final double amount;
  final String description;
  final String? walletCardId;
  final String currency;
}

final class WalletRequestMoney extends WalletEvent {
  const WalletRequestMoney({
    this.payerUserId,
    this.payerCiervoUserCode,
    required this.amount,
    required this.description,
    this.chatConversationId,
    this.businessId,
    this.bookingId,
    this.currency = 'COP',
    this.preferredPaymentMethod,
  });

  final String? payerUserId;
  final String? payerCiervoUserCode;
  final double amount;
  final String description;
  final String? chatConversationId;
  final int? businessId;
  final int? bookingId;
  final String currency;
  final String? preferredPaymentMethod;
}

final class WalletLoadPaymentRequests extends WalletEvent {
  const WalletLoadPaymentRequests();
}

final class WalletApprovePaymentRequest extends WalletEvent {
  const WalletApprovePaymentRequest(
    this.id, {
    this.useBackupCard = false,
    this.familyPaymentCardId,
  });

  final String id;
  final bool useBackupCard;
  final String? familyPaymentCardId;
}

final class WalletRejectPaymentRequest extends WalletEvent {
  const WalletRejectPaymentRequest(this.id, this.reason);

  final String id;
  final String reason;
}

final class WalletCancelPaymentRequest extends WalletEvent {
  const WalletCancelPaymentRequest(this.id);

  final String id;
}

final class WalletRechargeByCiervoId extends WalletEvent {
  const WalletRechargeByCiervoId({
    required this.targetCiervoUserCode,
    required this.amount,
    this.description,
    this.currency = 'COP',
  });

  final String targetCiervoUserCode;
  final double amount;
  final String? description;
  final String currency;
}
