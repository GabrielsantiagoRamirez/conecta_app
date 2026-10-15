import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import '../../data/services/mercado_pago_card_tokenizer.dart';

sealed class AddFamilyCardEvent {
  const AddFamilyCardEvent();
}

final class AddFamilyCardCountryRequested extends AddFamilyCardEvent {
  const AddFamilyCardCountryRequested();
}

final class AddFamilyCardTokenizeRequested extends AddFamilyCardEvent {
  const AddFamilyCardTokenizeRequested({
    required this.cardNumber,
    required this.securityCode,
    required this.expirationMonth,
    required this.expirationYear,
    required this.cardholderName,
    required this.identificationType,
    required this.identificationNumber,
  });

  final String cardNumber;
  final String securityCode;
  final String expirationMonth;
  final String expirationYear;
  final String cardholderName;
  final String identificationType;
  final String identificationNumber;
}

class AddFamilyCardState {
  const AddFamilyCardState({
    this.resolvingCountry = true,
    this.countryCode = '',
    this.assumedDefaultCountry = false,
    this.countryNonce = 0,
    this.tokenizing = false,
    this.cardToken,
    this.tokenError,
    this.tokenNonce = 0,
    this.expirationMonth,
    this.expirationYear,
  });

  final bool resolvingCountry;
  final String countryCode;
  final bool assumedDefaultCountry;
  final int countryNonce;
  final bool tokenizing;
  final String? cardToken;
  final String? tokenError;
  final int tokenNonce;
  final int? expirationMonth;
  final int? expirationYear;

  AddFamilyCardState copyWith({
    bool? resolvingCountry,
    String? countryCode,
    bool? assumedDefaultCountry,
    int? countryNonce,
    bool? tokenizing,
    String? cardToken,
    String? tokenError,
    int? tokenNonce,
    int? expirationMonth,
    int? expirationYear,
    bool clearCardToken = false,
    bool clearTokenError = false,
  }) {
    return AddFamilyCardState(
      resolvingCountry: resolvingCountry ?? this.resolvingCountry,
      countryCode: countryCode ?? this.countryCode,
      assumedDefaultCountry:
          assumedDefaultCountry ?? this.assumedDefaultCountry,
      countryNonce: countryNonce ?? this.countryNonce,
      tokenizing: tokenizing ?? this.tokenizing,
      cardToken: clearCardToken ? null : cardToken ?? this.cardToken,
      tokenError: clearTokenError ? null : tokenError ?? this.tokenError,
      tokenNonce: tokenNonce ?? this.tokenNonce,
      expirationMonth: expirationMonth ?? this.expirationMonth,
      expirationYear: expirationYear ?? this.expirationYear,
    );
  }
}

class AddFamilyCardBloc extends Bloc<AddFamilyCardEvent, AddFamilyCardState> {
  AddFamilyCardBloc(this._payments, this._tokenizer)
    : super(const AddFamilyCardState()) {
    on<AddFamilyCardCountryRequested>(_onCountry);
    on<AddFamilyCardTokenizeRequested>(_onTokenize, transformer: droppable());
  }

  final PaymentsRepository _payments;
  final MercadoPagoCardTokenizer _tokenizer;

  Future<void> _onCountry(
    AddFamilyCardCountryRequested event,
    Emitter<AddFamilyCardState> emit,
  ) async {
    var countryCode = '';
    var assumed = false;
    try {
      final configResult = await _payments.config();
      if (isClosed || emit.isDone) return;
      configResult.when(
        success: (config) {
          assumed = config.assumedDefaultCountry;
          final resolved =
              config.tokenizerCountryCode ??
              CountryRegistration.countryCodeFromCurrency(config.currency);
          if (resolved != null && resolved.isNotEmpty) {
            countryCode = resolved;
          }
        },
        failure: (_) {},
      );
    } catch (_) {}
    if (isClosed || emit.isDone) return;
    emit(
      state.copyWith(
        resolvingCountry: false,
        countryCode: countryCode,
        assumedDefaultCountry: assumed,
        countryNonce: state.countryNonce + 1,
      ),
    );
  }

  Future<void> _onTokenize(
    AddFamilyCardTokenizeRequested event,
    Emitter<AddFamilyCardState> emit,
  ) async {
    emit(state.copyWith(tokenizing: true, clearTokenError: true));
    try {
      final configResult = await _payments.config();
      if (isClosed || emit.isDone) return;
      final publicKey = configResult.when(
        success: (config) {
          final block = config.mercadoPagoBlockReason;
          if (block != null) {
            throw MercadoPagoTokenizationException(block);
          }
          return config.publicKey;
        },
        failure: (_) => throw MercadoPagoTokenizationException(
          'No pudimos obtener la configuración de Mercado Pago.',
        ),
      );
      final expiration = MercadoPagoCardExpiration.parse(
        event.expirationMonth,
        event.expirationYear,
      );
      final cardToken = await _tokenizer.createCardToken(
        publicKey: publicKey,
        cardNumber: event.cardNumber,
        securityCode: event.securityCode,
        expirationMonth: expiration.month,
        expirationYear: expiration.year,
        cardholderName: event.cardholderName,
        identificationType: event.identificationType,
        identificationNumber: event.identificationNumber,
      );
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          tokenizing: false,
          cardToken: cardToken,
          expirationMonth: expiration.month,
          expirationYear: expiration.year,
          tokenNonce: state.tokenNonce + 1,
          clearTokenError: true,
        ),
      );
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          tokenizing: false,
          tokenError: MercadoPagoTokenizationException.fromObject(
            error,
          ).message,
          tokenNonce: state.tokenNonce + 1,
          clearCardToken: true,
        ),
      );
    }
  }
}
