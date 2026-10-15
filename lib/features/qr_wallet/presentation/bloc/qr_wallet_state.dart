import '../../domain/entities/ciervo_qr_item.dart';

enum QrWalletStatus { initial, loading, ready, failure }

enum QrWalletEffect { none, detail, redeemed, failed }

class QrWalletState {
  const QrWalletState({
    this.status = QrWalletStatus.initial,
    this.bookings = const [],
    this.tickets = const [],
    this.giftCards = const [],
    this.benefits = const [],
    this.points,
    this.errors = const [],
    this.errorMessage,
    this.detail,
    this.effect = QrWalletEffect.none,
    this.effectSerial = 0,
  });

  final QrWalletStatus status;
  final List<CiervoQrItem> bookings;
  final List<CiervoQrItem> tickets;
  final List<CiervoQrItem> giftCards;
  final List<CiervoQrItem> benefits;
  final int? points;
  final List<String> errors;
  final String? errorMessage;
  final CiervoQrItem? detail;
  final QrWalletEffect effect;
  final int effectSerial;

  List<CiervoQrItem> get activeItems => [
    ...bookings,
    ...tickets,
    ...giftCards,
    ...benefits,
  ].where((item) => item.status == CiervoQrStatus.active).toList();

  QrWalletState copyWith({
    QrWalletStatus? status,
    List<CiervoQrItem>? bookings,
    List<CiervoQrItem>? tickets,
    List<CiervoQrItem>? giftCards,
    List<CiervoQrItem>? benefits,
    int? points,
    bool clearPoints = false,
    List<String>? errors,
    String? errorMessage,
    bool clearError = false,
    CiervoQrItem? detail,
    bool clearDetail = false,
    QrWalletEffect? effect,
    int? effectSerial,
  }) {
    return QrWalletState(
      status: status ?? this.status,
      bookings: bookings ?? this.bookings,
      tickets: tickets ?? this.tickets,
      giftCards: giftCards ?? this.giftCards,
      benefits: benefits ?? this.benefits,
      points: clearPoints ? null : points ?? this.points,
      errors: errors ?? this.errors,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      detail: clearDetail ? null : detail ?? this.detail,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}
