import '../../../wallet/domain/entities/ciervo_wallet_identity.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../domain/entities/qr_scan_models.dart';
import 'qr_hub_event.dart';

enum QrHubStatus { initial, loading, ready, failure }

class QrHubState {
  const QrHubState({
    this.status = QrHubStatus.initial,
    this.identity,
    this.errorMessage,
    this.navigation,
    this.effectSerial = 0,
  });

  final QrHubStatus status;
  final CiervoWalletIdentity? identity;
  final String? errorMessage;
  final QrScanNavigation? navigation;
  final int effectSerial;

  QrHubState copyWith({
    QrHubStatus? status,
    CiervoWalletIdentity? identity,
    String? errorMessage,
    bool clearError = false,
    QrScanNavigation? navigation,
    int? effectSerial,
  }) {
    return QrHubState(
      status: status ?? this.status,
      identity: identity ?? this.identity,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      navigation: navigation ?? this.navigation,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}

enum QrMerchantPayStatus { initial, loading, ready, failure }

enum QrMerchantPayEffect { none, paid, failed }

class QrMerchantPayState {
  const QrMerchantPayState({
    this.status = QrMerchantPayStatus.initial,
    this.details,
    this.cards = const [],
    this.selectedCard,
    this.paying = false,
    this.errorMessage,
    this.failure,
    this.lastPayment,
    this.effect = QrMerchantPayEffect.none,
    this.effectSerial = 0,
  });

  final QrMerchantPayStatus status;
  final QrPaymentDetails? details;
  final List<WalletCard> cards;
  final WalletCard? selectedCard;
  final bool paying;
  final String? errorMessage;
  final Object? failure;
  final QrPaymentResult? lastPayment;
  final QrMerchantPayEffect effect;
  final int effectSerial;

  QrMerchantPayState copyWith({
    QrMerchantPayStatus? status,
    QrPaymentDetails? details,
    List<WalletCard>? cards,
    WalletCard? selectedCard,
    bool clearCard = false,
    bool? paying,
    String? errorMessage,
    bool clearError = false,
    Object? failure,
    bool clearFailure = false,
    QrPaymentResult? lastPayment,
    QrMerchantPayEffect? effect,
    int? effectSerial,
  }) {
    return QrMerchantPayState(
      status: status ?? this.status,
      details: details ?? this.details,
      cards: cards ?? this.cards,
      selectedCard: clearCard ? null : selectedCard ?? this.selectedCard,
      paying: paying ?? this.paying,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      failure: clearFailure ? null : failure ?? this.failure,
      lastPayment: lastPayment ?? this.lastPayment,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}

class QrPreviewState {
  const QrPreviewState({this.redeeming = false, this.errorMessage, this.redeemed = false});

  final bool redeeming;
  final String? errorMessage;
  final bool redeemed;

  QrPreviewState copyWith({
    bool? redeeming,
    String? errorMessage,
    bool clearError = false,
    bool? redeemed,
  }) {
    return QrPreviewState(
      redeeming: redeeming ?? this.redeeming,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      redeemed: redeemed ?? this.redeemed,
    );
  }
}
