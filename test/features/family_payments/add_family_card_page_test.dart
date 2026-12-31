import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ciervo_clud/core/di/service_locator.dart';
import 'package:ciervo_clud/core/result/result.dart';
import 'package:ciervo_clud/features/family_payments/data/services/mercado_pago_card_tokenizer.dart';
import 'package:ciervo_clud/features/payments/domain/entities/payment_config.dart';
import 'package:ciervo_clud/features/payments/domain/repositories/payments_repository.dart';
import 'package:ciervo_clud/features/family_payments/domain/repositories/family_payments_repository.dart';
import 'package:ciervo_clud/features/family_payments/presentation/bloc/family_payment_methods_bloc.dart';
import 'package:ciervo_clud/features/family_payments/presentation/pages/add_family_card_page.dart';

class _FakeFamilyPaymentsRepository implements FamilyPaymentsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePaymentsRepository extends Fake implements PaymentsRepository {
  @override
  Future<Result<PaymentConfig>> config() async => Failure(Exception('offline'));
}

void main() {
  setUp(() {
    getIt.registerSingleton<PaymentsRepository>(_FakePaymentsRepository());
    getIt.registerSingleton<MercadoPagoCardTokenizer>(MercadoPagoCardTokenizer());
    if (getIt.isRegistered<FamilyPaymentsRepository>()) {
      getIt.unregister<FamilyPaymentsRepository>();
    }
    getIt.registerSingleton<FamilyPaymentsRepository>(
      _FakeFamilyPaymentsRepository(),
    );
  });

  tearDown(() {
    getIt.unregister<PaymentsRepository>();
    getIt.unregister<MercadoPagoCardTokenizer>();
    if (getIt.isRegistered<FamilyPaymentsRepository>()) {
      getIt.unregister<FamilyPaymentsRepository>();
    }
  });

  testWidgets('AddFamilyCardPage provee FamilyPaymentMethodsBloc', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AddFamilyCardPage()));

    expect(find.byType(BlocProvider<FamilyPaymentMethodsBloc>), findsOneWidget);
    expect(find.byType(AppBar), findsOneWidget);
  });
}
