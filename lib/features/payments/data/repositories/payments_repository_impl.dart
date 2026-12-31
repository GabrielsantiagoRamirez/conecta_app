import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/payment_config.dart';
import '../../domain/entities/payment_history_item.dart';
import '../../domain/entities/payment_intent.dart';
import '../../domain/repositories/payments_repository.dart';
import '../dtos/payment_dtos.dart';
import '../datasources/payments_remote_datasource.dart';

class PaymentsRepositoryImpl implements PaymentsRepository {
  const PaymentsRepositoryImpl(this._remote);

  final PaymentsRemoteDataSource _remote;

  @override
  Future<Result<PaymentConfig>> config() =>
      _guard(() async => (await _remote.config()).toDomain());

  @override
  Future<Result<PaymentIntent>> createWalletRecharge({
    required String walletCardId,
    required double amount,
    required String currency,
    required String idempotencyKey,
  }) => _guard(() async {
    final countryCode = CountryRegistration.countryCodeFromCurrency(currency);
    if (countryCode == null || !const {'CO', 'CL'}.contains(countryCode)) {
      throw ArgumentError.value(currency, 'currency', 'Mercado Pago solo admite COP/CO o CLP/CL.');
    }
    final parsedCard = int.tryParse(walletCardId);
    try {
      return (await _remote.createIntent({
        'type': 'wallet_recharge',
        'amount': CountryRegistration.mercadoPagoCheckoutAmount(
          amount,
          currency,
        ),
        'currency': currency.toUpperCase(),
        'countryCode': countryCode,
        'walletCardId': parsedCard ?? walletCardId,
        'idempotencyKey': idempotencyKey,
      })).toDomain();
    } catch (_) {
      return (await _remote.legacyWalletRecharge(
        walletCardId: walletCardId,
        amount: amount,
        idempotencyKey: idempotencyKey,
        currency: currency,
      )).toDomain();
    }
  });

  @override
  Future<Result<PaymentIntent>> createDeliveryPayment({
    required String deliveryOrderId,
    required String idempotencyKey,
  }) => _guard(() async {
    final countryContext = _countryContext(await _remote.config());
    return (await _remote.createIntent({
      'type': 'delivery_order',
      'deliveryOrderId': int.tryParse(deliveryOrderId) ?? deliveryOrderId,
      ...countryContext,
      'idempotencyKey': idempotencyKey,
    })).toDomain();
  });

  @override
  Future<Result<PaymentIntent>> createBookingPayment({
    required String bookingId,
    required String businessId,
    required String idempotencyKey,
  }) => _guard(() async {
    final countryContext = _countryContext(await _remote.config());
    return (await _remote.createIntent({
      'type': 'booking',
      'bookingId': int.tryParse(bookingId) ?? bookingId,
      'businessId': int.tryParse(businessId) ?? businessId,
      ...countryContext,
      'idempotencyKey': idempotencyKey,
    })).toDomain();
  });

  @override
  Future<Result<PaymentIntent>> createMembershipSubscribeIntent({
    required String membershipPlanId,
    required String idempotencyKey,
  }) => _guard(
    () async => (await _remote.membershipSubscribeIntent(
      membershipPlanId: membershipPlanId,
      idempotencyKey: idempotencyKey,
    )).toDomain(),
  );

  @override
  Future<Result<PaymentIntent>> intent(String id) =>
      _guard(() async => (await _remote.intent(id)).toDomain());

  @override
  Future<Result<PaymentIntent>> pollIntent(
    String id, {
    Duration interval = const Duration(seconds: 3),
    int maxAttempts = 20,
  }) async {
    PaymentIntent? last;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final result = await intent(id);
      result.when(success: (intent) => last = intent, failure: (_) {});
      if (last?.isTerminal == true) return Success(last!);
      await Future<void>.delayed(interval);
    }
    if (last != null) return Success(last!);
    return Failure(ErrorMapper.fromObject('No se pudo confirmar el pago.'));
  }

  @override
  Future<Result<List<PaymentHistoryItem>>> myPayments({
    String? type,
    String? status,
    int page = 1,
    int pageSize = 20,
  }) => _guard(
    () async => (await _remote.myPayments(
      type: type,
      status: status,
      page: page,
      pageSize: pageSize,
    )).map((item) => item.toDomain()).toList(),
  );

  @override
  Future<Result<PaymentHistoryItem>> myPayment(String id) =>
      _guard(() async => (await _remote.myPayment(id)).toDomain());

  Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Success(await action());
    } catch (error) {
      return Failure(ErrorMapper.fromObject(error));
    }
  }

  Map<String, String> _countryContext(PaymentConfigDto config) {
    final country = config.countryCode.trim().toUpperCase();
    final currency = config.currency.trim().toUpperCase();
    if ((country == 'CO' && currency == 'COP') ||
        (country == 'CL' && currency == 'CLP')) {
      return {'countryCode': country, 'currency': currency};
    }
    throw StateError('El backend no devolvió un país y moneda compatibles para el pago.');
  }
}
