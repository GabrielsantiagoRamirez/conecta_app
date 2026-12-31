import 'dart:io';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/utils/ciervo_id_qr.dart';
import '../../../payment_engine/data/payment_engine_repository.dart';
import '../../../payment_engine/domain/payment_engine_models.dart';
import '../../../marketplace/domain/repositories/marketplace_repository.dart';
import '../../../reservations/data/booking_repository.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../data/qr_scan_repository.dart';
import '../../domain/entities/qr_scan_models.dart';
import 'qr_hub_event.dart';
import 'qr_hub_state.dart';

export 'qr_hub_event.dart';
export 'qr_hub_state.dart';

class QrHubBloc extends Bloc<QrHubEvent, QrHubState> {
  QrHubBloc({
    required QrScanRepository scans,
    required WalletRepository wallet,
    required BookingRepository bookings,
    required MarketplaceRepository marketplace,
    required PaymentEngineRepository payments,
    required LocationService location,
  }) : _scans = scans,
       _wallet = wallet,
       _bookings = bookings,
       _marketplace = marketplace,
       _payments = payments,
       _location = location,
       super(const QrHubState()) {
    on<QrHubIdentityRequested>(_onIdentity);
    on<QrHubScanRequested>(_onScan);
  }

  final QrScanRepository _scans;
  final WalletRepository _wallet;
  final BookingRepository _bookings;
  final MarketplaceRepository _marketplace;
  final PaymentEngineRepository _payments;
  final LocationService _location;

  Future<T> runFor<T>(QrHubEvent event) async {
    add(event);
    final value = await event.completer.future;
    return value as T;
  }

  Future<void> _onIdentity(
    QrHubIdentityRequested event,
    Emitter<QrHubState> emit,
  ) async {
    emit(state.copyWith(status: QrHubStatus.loading, clearError: true));
    final result = await _wallet.myCiervoId();
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (identity) => emit(
        state.copyWith(
          status: QrHubStatus.ready,
          identity: identity,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: QrHubStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
    _finish(event, state.identity);
  }

  Future<void> _onScan(
    QrHubScanRequested event,
    Emitter<QrHubState> emit,
  ) async {
    final raw = event.raw.trim();
    if (raw.isEmpty) {
      _finish(event, null);
      return;
    }
    final QrScanNavigation navigation;
    if (PaymentEngineToken.looksLikeEnginePayload(raw)) {
      navigation = await _paymentEngine(raw);
    } else {
      final resolved = await _scans.resolve(raw);
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      navigation = await resolved.when(
        success: (value) => _routeResolved(raw, value),
        failure: (error) => _fallback(raw, error),
      );
    }
    if (isClosed || emit.isDone) {
      _finish(event, navigation);
      return;
    }
    emit(
      state.copyWith(
        navigation: navigation,
        effectSerial: state.effectSerial + 1,
        status: QrHubStatus.ready,
      ),
    );
    _finish(event, navigation);
  }

  Future<QrScanNavigation> _routeResolved(
    String raw,
    QrResolveResult resolved,
  ) async {
    if (resolved.isPayment) {
      final token = resolved.token ?? _extractPaymentToken(raw);
      if (token == null || token.isEmpty) {
        return const QrScanShowMessage('No pudimos leer el QR de pago.');
      }
      return QrScanOpenMerchant(token);
    }
    if (resolved.isCiervoUser) {
      final code = resolved.code ?? CiervoIdQr.parse(raw);
      if (code == null) {
        return const QrScanShowMessage('Trans Conecta ID no reconocido.');
      }
      return _openUser(code);
    }
    if (resolved.isUniversal) return _openPreview(raw);
    if (resolved.isBookingCode) {
      return _openBooking(resolved.code ?? raw.trim().toUpperCase());
    }
    if (resolved.isTicketCode) {
      return const QrScanShowMessage(
        'Este codigo es una entrada. Usa Mi QR para mostrarla al personal del evento.',
      );
    }
    if (resolved.isGiftCardCode) {
      return const QrScanShowMessage(
        'Las tarjetas regalo se validan con codigo y PIN desde Mis accesos.',
      );
    }
    if (resolved.isUnknown) return _fallback(raw, null);
    return QrScanShowMessage(
      resolved.description ?? 'Tipo de QR no soportado (${resolved.channel}).',
    );
  }

  Future<QrScanNavigation> _openPreview(String raw) async {
    final result = await _scans.validate(
      token: raw,
      deviceInfo: 'CiervoApp ${Platform.operatingSystem}',
    );
    return result.when(
      success: (preview) {
        if (!preview.valid) {
          return QrScanShowMessage(preview.message ?? 'QR no valido o expirado.');
        }
        return QrScanOpenPreview(preview: preview, raw: raw);
      },
      failure: (error) => QrScanShowMessage(UserErrorMessage.from(error)),
    );
  }

  Future<QrScanNavigation> _openBooking(String code) async {
    final result = await _bookings.getByCode(code);
    return result.when(
      success: QrScanOpenBooking.new,
      failure: (error) => QrScanShowMessage(UserErrorMessage.from(error)),
    );
  }

  Future<QrScanNavigation> _openUser(String code) async {
    final result = await _wallet.resolveUser(code);
    return result.when(
      success: QrScanOpenUser.new,
      failure: (error) => QrScanShowMessage(UserErrorMessage.from(error)),
    );
  }

  Future<QrScanNavigation> _fallback(String raw, Object? resolveError) async {
    final code = CiervoIdQr.parse(raw);
    if (code != null) return _openUser(code);
    if (_looksLikeBusinessQr(raw)) {
      final storeId = await _marketplaceStore(raw);
      if (storeId != null) return QrScanOpenStore(storeId);
    }
    if (resolveError == null) {
      return const QrScanShowMessage(
        'QR no reconocido. Verifica que sea un codigo Trans Conecta valido.',
      );
    }
    return QrScanShowMessage(UserErrorMessage.from(resolveError));
  }

  Future<int?> _marketplaceStore(String raw) async {
    double? lat;
    double? lng;
    try {
      final location = await _location.currentLocation();
      lat = location.latitude;
      lng = location.longitude;
    } catch (_) {}
    final result = await _marketplace.scanQr(
      qrCode: raw,
      latitude: lat,
      longitude: lng,
    );
    return result.when(success: (store) => store.storeId, failure: (_) => null);
  }

  Future<QrScanNavigation> _paymentEngine(String raw) async {
    final token = PaymentEngineToken.fromRaw(raw);
    final result = await _payments.resolvePublic(token: token, payload: raw);
    return result.when(
      success: QrScanOpenPaymentEngine.new,
      failure: (error) => QrScanShowMessage(UserErrorMessage.from(error)),
    );
  }

  bool _looksLikeBusinessQr(String raw) {
    final lower = raw.toLowerCase();
    return lower.contains('ciervo://business') ||
        lower.contains('/business/') ||
        lower.startsWith('ciervo-') ||
        RegExp(r'^\d+$').hasMatch(raw.trim());
  }

  String? _extractPaymentToken(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      return uri.pathSegments.last;
    }
    if (raw.startsWith('CIERVO-QR-')) return raw;
    return null;
  }

  void _finish(QrHubEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}

class QrMerchantPayBloc extends Bloc<QrMerchantPayEvent, QrMerchantPayState> {
  QrMerchantPayBloc(this._scans, {required WalletRepository wallet})
    : _wallet = wallet,
      super(const QrMerchantPayState()) {
    on<QrMerchantPayLoadRequested>(_onLoad);
    on<QrMerchantPayCardSelected>(_onCard);
    on<QrMerchantPayWalletRequested>(_onWallet, transformer: droppable());
    on<QrMerchantPayMercadoPagoRequested>(
      _onMercadoPago,
      transformer: droppable(),
    );
  }

  final QrScanRepository _scans;
  final WalletRepository _wallet;

  Future<void> run(QrMerchantPayEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<T> runFor<T>(QrMerchantPayEvent event) async {
    add(event);
    final value = await event.completer.future;
    return value as T;
  }

  Future<void> _onLoad(
    QrMerchantPayLoadRequested event,
    Emitter<QrMerchantPayState> emit,
  ) async {
    emit(
      state.copyWith(status: QrMerchantPayStatus.loading, clearError: true),
    );
    final detailsResult = await _scans.paymentDetails(event.token);
    if (isClosed || emit.isDone) {
      _finishPay(event, null);
      return;
    }
    final failed = detailsResult.when(
      success: (details) {
        emit(
          state.copyWith(
            status: QrMerchantPayStatus.ready,
            details: details,
            clearError: true,
          ),
        );
        return false;
      },
      failure: (error) {
        emit(
          state.copyWith(
            status: QrMerchantPayStatus.failure,
            errorMessage: UserErrorMessage.from(error),
            failure: error,
          ),
        );
        return true;
      },
    );
    if (failed) {
      _finishPay(event, null);
      return;
    }
    final cardsResult = await _wallet.cards();
    if (isClosed || emit.isDone) {
      _finishPay(event, null);
      return;
    }
    cardsResult.when(
      success: (items) {
        final selected = items.where((card) => card.isPrimary).firstOrNull ??
            items.firstOrNull;
        emit(state.copyWith(cards: items, selectedCard: selected));
      },
      failure: (_) {},
    );
    _finishPay(event, state.details);
  }

  void _onCard(
    QrMerchantPayCardSelected event,
    Emitter<QrMerchantPayState> emit,
  ) {
    final card = state.cards
        .where((item) => item.id == event.cardId)
        .firstOrNull;
    emit(
      state.copyWith(selectedCard: card, clearCard: card == null),
    );
    _finishPay(event, card);
  }

  Future<void> _onWallet(
    QrMerchantPayWalletRequested event,
    Emitter<QrMerchantPayState> emit,
  ) async {
    emit(state.copyWith(paying: true, clearError: true, clearFailure: true));
    final result = await _scans.payWithWallet(
      token: event.token,
      walletCardId: event.walletCardId,
      idempotencyKey: event.idempotencyKey,
    );
    if (isClosed || emit.isDone) {
      _finishPay(event, null);
      return;
    }
    QrPaymentResult? payment;
    result.when(
      success: (value) {
        payment = value;
        emit(
          state.copyWith(
            paying: false,
            lastPayment: value,
            effect: QrMerchantPayEffect.paid,
            effectSerial: state.effectSerial + 1,
            clearError: true,
            clearFailure: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          paying: false,
          failure: error,
          errorMessage: UserErrorMessage.from(error),
          effect: QrMerchantPayEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finishPay(event, payment);
  }

  Future<void> _onMercadoPago(
    QrMerchantPayMercadoPagoRequested event,
    Emitter<QrMerchantPayState> emit,
  ) async {
    emit(state.copyWith(paying: true, clearError: true, clearFailure: true));
    final result = await _scans.payWithMercadoPago(
      token: event.token,
      idempotencyKey: event.idempotencyKey,
    );
    if (isClosed || emit.isDone) {
      _finishPay(event, null);
      return;
    }
    QrPaymentResult? payment;
    result.when(
      success: (value) {
        payment = value;
        emit(
          state.copyWith(
            paying: false,
            lastPayment: value,
            effect: QrMerchantPayEffect.paid,
            effectSerial: state.effectSerial + 1,
            clearFailure: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          paying: false,
          failure: error,
          errorMessage: UserErrorMessage.from(error),
          effect: QrMerchantPayEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finishPay(event, payment);
  }

  void _finishPay(QrMerchantPayEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}

class QrPreviewBloc extends Bloc<QrPreviewEvent, QrPreviewState> {
  QrPreviewBloc(this._scans) : super(const QrPreviewState()) {
    on<QrPreviewRedeemRequested>(_onRedeem, transformer: droppable());
  }

  final QrScanRepository _scans;

  Future<bool> runFor(QrPreviewEvent event) async {
    add(event);
    final value = await event.completer.future;
    return value == true;
  }

  Future<void> _onRedeem(
    QrPreviewRedeemRequested event,
    Emitter<QrPreviewState> emit,
  ) async {
    emit(state.copyWith(redeeming: true, clearError: true, redeemed: false));
    final result = await _scans.redeemCoupon(event.couponId);
    if (isClosed || emit.isDone) {
      if (!event.completer.isCompleted) event.completer.complete(false);
      return;
    }
    var ok = false;
    result.when(
      success: (_) {
        ok = true;
        emit(state.copyWith(redeeming: false, redeemed: true, clearError: true));
      },
      failure: (error) => emit(
        state.copyWith(
          redeeming: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
    if (!event.completer.isCompleted) event.completer.complete(ok);
  }
}
