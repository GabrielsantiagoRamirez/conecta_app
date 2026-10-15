import 'package:ciervo_clud/features/payments/data/dtos/payment_dtos.dart';
import 'package:ciervo_clud/features/wallet/data/dtos/wallet_operation_dtos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('payments/config Chile no asume CO', () {
    final config = PaymentConfigDto.fromJson({
      'countryCode': 'CL',
      'currency': 'CLP',
      'enabled': true,
      'publicKey': 'APP_USR-0828c323-chile',
      'countryFromProfile': true,
      'assumedDefaultCountry': false,
    }).toDomain();

    expect(config.countryCode, 'CL');
    expect(config.currency, 'CLP');
    expect(config.assumedDefaultCountry, isFalse);
    expect(config.mercadoPagoBlockReason, isNull);
  });

  test('payments/config sin país bloquea tokenizer', () {
    final config = PaymentConfigDto.fromJson({
      'countryCode': 'CO',
      'currency': 'COP',
      'enabled': true,
      'publicKey': 'APP_USR-colombia',
      'countryFromProfile': false,
      'assumedDefaultCountry': true,
    }).toDomain();

    expect(config.assumedDefaultCountry, isTrue);
    expect(config.mercadoPagoBlockReason, isNotNull);
  });

  test('payments/config no inventa COP si falta currency', () {
    final config = PaymentConfigDto.fromJson({
      'enabled': true,
      'publicKey': 'APP_USR-x',
    }).toDomain();

    expect(config.currency, isEmpty);
    expect(config.countryCode, isEmpty);
    expect(config.assumedDefaultCountry, isFalse);
  });

  test('recarga lee preferenceId o providerPreferenceId', () {
    final fromPreference = RechargeIntentDto.fromJson({
      'id': '1',
      'preferenceId': 'pref-a',
      'checkoutUrl': 'https://www.mercadopago.cl/checkout',
    });
    final fromProvider = RechargeIntentDto.fromJson({
      'intent': {'id': '2', 'status': 'pending'},
      'providerPreferenceId': 'pref-b',
      'initPoint': 'https://www.mercadopago.cl/checkout',
      'countryFromProfile': true,
    });

    expect(fromPreference.preferenceId, 'pref-a');
    expect(fromProvider.preferenceId, 'pref-b');
    expect(fromProvider.assumedDefaultCountry, isFalse);
  });

  test('recarga con countryFromProfile false asume default', () {
    final dto = RechargeIntentDto.fromJson({
      'id': '3',
      'preferenceId': 'pref',
      'checkoutUrl': 'https://www.mercadopago.com.co/checkout',
      'countryFromProfile': false,
    });
    expect(dto.assumedDefaultCountry, isTrue);
  });
}
