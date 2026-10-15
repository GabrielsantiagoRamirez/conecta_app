import '../../domain/models/secure_shipment.dart';
import '../../../wallet/domain/entities/wallet_card.dart';

enum SecureShipmentStatus { initial, loading, ready, failure }

enum SecureShipmentEffect {
  none,
  failed,
  created,
  accepted,
  rejected,
  cancelled,
  held,
  insufficient,
  pins,
  validated,
  synced,
  paid,
  receipt,
  disputed,
}

class SecureShipmentState {
  const SecureShipmentState({
    this.status = SecureShipmentStatus.initial,
    this.busy = false,
    this.sent = const [],
    this.received = const [],
    this.report,
    this.shipment,
    this.currentUserId,
    this.receiverUserId,
    this.receiverName,
    this.errorMessage,
    this.successMessage,
    this.pinBlockedUntil,
    this.rechargeCard,
    this.receipt,
    this.effect = SecureShipmentEffect.none,
    this.effectSerial = 0,
  });

  final SecureShipmentStatus status;
  final bool busy;
  final List<SecureShipment> sent;
  final List<SecureShipment> received;
  final SecureShipmentReport? report;
  final SecureShipment? shipment;
  final String? currentUserId;
  final String? receiverUserId;
  final String? receiverName;
  final String? errorMessage;
  final String? successMessage;
  final DateTime? pinBlockedUntil;
  final WalletCard? rechargeCard;
  final Map<String, dynamic>? receipt;
  final SecureShipmentEffect effect;
  final int effectSerial;

  SecureShipmentState copyWith({
    SecureShipmentStatus? status,
    bool? busy,
    List<SecureShipment>? sent,
    List<SecureShipment>? received,
    SecureShipmentReport? report,
    SecureShipment? shipment,
    String? currentUserId,
    String? receiverUserId,
    String? receiverName,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    DateTime? pinBlockedUntil,
    WalletCard? rechargeCard,
    bool clearRecharge = false,
    Map<String, dynamic>? receipt,
    SecureShipmentEffect? effect,
    int? effectSerial,
  }) {
    return SecureShipmentState(
      status: status ?? this.status,
      busy: busy ?? this.busy,
      sent: sent ?? this.sent,
      received: received ?? this.received,
      report: report ?? this.report,
      shipment: shipment ?? this.shipment,
      currentUserId: currentUserId ?? this.currentUserId,
      receiverUserId: receiverUserId ?? this.receiverUserId,
      receiverName: receiverName ?? this.receiverName,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      successMessage: successMessage ?? this.successMessage,
      pinBlockedUntil: pinBlockedUntil ?? this.pinBlockedUntil,
      rechargeCard: clearRecharge ? null : rechargeCard ?? this.rechargeCard,
      receipt: receipt ?? this.receipt,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }

  SecureShipmentState effectOf(
    SecureShipmentEffect next, {
    String? errorMessage,
    String? successMessage,
    bool clearError = false,
    bool busy = false,
    SecureShipment? shipment,
    DateTime? pinBlockedUntil,
    WalletCard? rechargeCard,
    bool clearRecharge = false,
    Map<String, dynamic>? receipt,
    SecureShipmentStatus? status,
  }) {
    return copyWith(
      effect: next,
      effectSerial: effectSerial + 1,
      errorMessage: errorMessage,
      clearError: clearError,
      successMessage: successMessage,
      busy: busy,
      shipment: shipment,
      pinBlockedUntil: pinBlockedUntil,
      rechargeCard: rechargeCard,
      clearRecharge: clearRecharge,
      receipt: receipt,
      status: status,
    );
  }
}
