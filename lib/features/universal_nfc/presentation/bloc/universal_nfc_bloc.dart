import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/session/auth_token_claims.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/utils/card_brand_detector.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../family_payments/data/services/mercado_pago_card_tokenizer.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import '../../domain/entities/universal_nfc_payment.dart';
import '../../domain/repositories/universal_nfc_repository.dart';
import '../utils/nfc_payment_ui.dart';
import 'universal_nfc_event.dart';
import 'universal_nfc_state.dart';

export 'universal_nfc_event.dart';
export 'universal_nfc_state.dart';

const _walletMethod = SavedPaymentMethod(
  id: 'wallet',
  type: 'wallet',
  brand: 'Ciervo',
  status: 'active',
  isDefault: true,
  isTokenized: false,
  displayName: 'Mi billetera Kids',
);

SavedPaymentMethod get kidWalletPaymentMethod => _walletMethod;

String _intentError(Object error) {
  final message = UserErrorMessage.from(error);
  final lower = message.toLowerCase();
  if (lower.contains('nfc') || lower.contains('plan')) {
    return NfcPaymentUi.rejectReasonMessage('NfcNotAvailable');
  }
  return message;
}

class UniversalNfcPayBloc extends Bloc<UniversalNfcPayEvent, UniversalNfcPayState> {
  UniversalNfcPayBloc(this._repository, {required PaymentsRepository payments})
    : _payments = payments,
      super(const UniversalNfcPayState()) {
    on<UniversalNfcPayStarted>(_onStarted);
    on<UniversalNfcPayContinueRequested>(_onContinue);
    on<UniversalNfcPayMethodsRequested>(_onMethods);
    on<UniversalNfcPayMethodSelected>(_onMethodSelected);
    on<UniversalNfcPayQuoteRequested>(_onQuote);
    on<UniversalNfcPayCreateRequested>(_onCreate, transformer: droppable());
    on<UniversalNfcPayBackRequested>(_onBack);
  }

  final UniversalNfcRepository _repository;
  final PaymentsRepository _payments;

  Future<void> run(UniversalNfcPayEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onStarted(
    UniversalNfcPayStarted event,
    Emitter<UniversalNfcPayState> emit,
  ) async {
    try {
      final config = await _payments.config();
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      config.when(
        success: (value) {
          final currency = value.currency.trim().toUpperCase();
          if (currency.isNotEmpty) {
            emit(state.copyWith(currency: currency));
          }
        },
        failure: (_) {},
      );
    } catch (_) {}
    _finish(event, null);
  }

  Future<void> _onContinue(
    UniversalNfcPayContinueRequested event,
    Emitter<UniversalNfcPayState> emit,
  ) async {
    final amount = event.amount;
    if (amount == null || amount <= 0) {
      emit(state.copyWith(errorMessage: 'Ingresa un monto válido.'));
      _finish(event, null);
      return;
    }
    emit(
      state.copyWith(clearError: true, step: UniversalNfcPayStep.methods),
    );
    await _loadMethods(emit);
    _finish(event, null);
  }

  Future<void> _onMethods(
    UniversalNfcPayMethodsRequested event,
    Emitter<UniversalNfcPayState> emit,
  ) async {
    await _loadMethods(emit);
    _finish(event, null);
  }

  void _onMethodSelected(
    UniversalNfcPayMethodSelected event,
    Emitter<UniversalNfcPayState> emit,
  ) {
    emit(state.copyWith(selectedMethod: event.method));
    _finish(event, null);
  }

  Future<void> _onQuote(
    UniversalNfcPayQuoteRequested event,
    Emitter<UniversalNfcPayState> emit,
  ) async {
    final amount = event.amount;
    final method = state.selectedMethod;
    if (amount == null || amount <= 0 || method == null) {
      _finish(event, null);
      return;
    }
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _repository.nfcQuote(
      amount: amount,
      currency: state.currency,
      paymentMethodId: method.id,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (quote) => emit(
        state.copyWith(
          quote: quote,
          currency: quote.currency,
          step: UniversalNfcPayStep.summary,
          loading: false,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
    _finish(event, null);
  }

  Future<void> _onCreate(
    UniversalNfcPayCreateRequested event,
    Emitter<UniversalNfcPayState> emit,
  ) async {
    final amount = event.amount;
    final method = state.selectedMethod;
    if (amount == null || amount <= 0 || method == null) {
      _finish(event, null);
      return;
    }
    emit(state.copyWith(loading: true, clearError: true));
    final merchant = event.merchantName.trim();
    final result = await _repository.createIntent(
      amount: amount,
      currency: state.currency,
      paymentMethodId: method.id,
      merchantName: merchant.isEmpty ? null : merchant,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (payment) => emit(
        state.copyWith(
          loading: false,
          payment: payment,
          effect: UniversalNfcPayEffect.sessionReady,
          effectSerial: state.effectSerial + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(loading: false, errorMessage: _intentError(error)),
      ),
    );
    _finish(event, null);
  }

  void _onBack(
    UniversalNfcPayBackRequested event,
    Emitter<UniversalNfcPayState> emit,
  ) {
    emit(
      state.copyWith(
        clearError: true,
        step: switch (state.step) {
          UniversalNfcPayStep.summary => UniversalNfcPayStep.methods,
          UniversalNfcPayStep.methods => UniversalNfcPayStep.amount,
          UniversalNfcPayStep.amount => UniversalNfcPayStep.amount,
        },
      ),
    );
    _finish(event, null);
  }

  Future<void> _loadMethods(Emitter<UniversalNfcPayState> emit) async {
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _repository.paymentMethods();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (methods) {
        final active = methods.where((method) => method.isActive).toList();
        final selected =
            active.where((method) => method.isDefault).firstOrNull ??
            active.firstOrNull;
        emit(
          state.copyWith(
            methods: active,
            selectedMethod: selected,
            clearSelected: selected == null,
            loading: false,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _finish(UniversalNfcPayEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}

class KidUniversalNfcPayBloc
    extends Bloc<KidUniversalNfcPayEvent, KidUniversalNfcPayState> {
  KidUniversalNfcPayBloc(
    this._repository, {
    required KidMeRepository kids,
    required SessionManager session,
    required this.businessName,
    required String businessId,
    int? merchantId,
  }) : _kids = kids,
       _session = session,
       _merchantId = merchantId ?? int.tryParse(businessId),
       super(
         KidUniversalNfcPayState(
           currency: CountryRegistration.currencyForCountry(
             CountryRegistration.defaultCountryCode(),
           ),
           country: CountryRegistration.defaultCountryCode(),
         ),
       ) {
    on<KidUniversalNfcPayStarted>(_onStarted);
    on<KidUniversalNfcPayQuoteRequested>(_onQuote);
    on<KidUniversalNfcPayCreateRequested>(_onCreate, transformer: droppable());
    on<KidUniversalNfcPayBackRequested>(_onBack);
  }

  final UniversalNfcRepository _repository;
  final KidMeRepository _kids;
  final SessionManager _session;
  final String businessName;
  final int? _merchantId;

  Future<void> _onStarted(
    KidUniversalNfcPayStarted event,
    Emitter<KidUniversalNfcPayState> emit,
  ) async {
    emit(state.copyWith(loading: true));
    final token = await _session.accessToken();
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    var childProfileId = state.childProfileId;
    if (token != null) {
      childProfileId = AuthTokenClaims.fromJwt(token).childProfileId;
    }
    final profileResult = await _kids.profile();
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    var country = state.country;
    var currency = state.currency;
    profileResult.when(
      success: (profile) {
        country = profile.countryCode.toUpperCase();
        currency = CountryRegistration.currencyForCountry(country);
        childProfileId ??= int.tryParse(profile.childProfileId);
      },
      failure: (_) {},
    );
    emit(
      state.copyWith(
        loading: false,
        country: country,
        currency: currency,
        childProfileId: childProfileId,
      ),
    );
    _finish(event, null);
  }

  Future<void> _onQuote(
    KidUniversalNfcPayQuoteRequested event,
    Emitter<KidUniversalNfcPayState> emit,
  ) async {
    final amount = event.amount;
    if (amount == null || amount <= 0) {
      emit(state.copyWith(errorMessage: 'Ingresa un monto válido.'));
      _finish(event, null);
      return;
    }
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _repository.nfcQuote(
      amount: amount,
      currency: state.currency,
      paymentMethodId: _walletMethod.id,
      childProfileId: state.childProfileId,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (quote) => emit(
        state.copyWith(
          quote: quote,
          currency: quote.currency,
          step: KidUniversalNfcPayStep.summary,
          loading: false,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
    _finish(event, null);
  }

  Future<void> _onCreate(
    KidUniversalNfcPayCreateRequested event,
    Emitter<KidUniversalNfcPayState> emit,
  ) async {
    final amount = event.amount;
    if (amount == null || amount <= 0) {
      _finish(event, null);
      return;
    }
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _repository.createIntent(
      amount: amount,
      currency: state.currency,
      paymentMethodId: _walletMethod.id,
      merchantName: businessName,
      merchantId: _merchantId,
      childProfileId: state.childProfileId,
      idempotencyKey: IdempotencyKey.generate('kid-universal-nfc'),
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (payment) => emit(
        state.copyWith(
          loading: false,
          payment: payment,
          effect: KidUniversalNfcPayEffect.sessionReady,
          effectSerial: state.effectSerial + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(loading: false, errorMessage: _intentError(error)),
      ),
    );
    _finish(event, null);
  }

  void _onBack(
    KidUniversalNfcPayBackRequested event,
    Emitter<KidUniversalNfcPayState> emit,
  ) {
    emit(
      state.copyWith(
        clearError: true,
        step: KidUniversalNfcPayStep.amount,
      ),
    );
    _finish(event, null);
  }

  void _finish(KidUniversalNfcPayEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}

class UniversalNfcSessionBloc
    extends Bloc<UniversalNfcSessionEvent, UniversalNfcSessionState> {
  UniversalNfcSessionBloc(
    this._repository, {
    required UniversalNfcPayment payment,
    required String merchantLabel,
  }) : super(
         UniversalNfcSessionState(
           payment: payment,
           merchantLabel: merchantLabel,
         ),
       ) {
    on<UniversalNfcSessionStarted>(_onStarted);
    on<UniversalNfcSessionPollRequested>(_onPoll, transformer: droppable());
    on<UniversalNfcSessionConfirmRequested>(
      _onConfirm,
      transformer: droppable(),
    );
    on<UniversalNfcSessionCancelRequested>(_onCancel, transformer: droppable());
  }

  final UniversalNfcRepository _repository;
  Timer? _pollTimer;
  bool _finished = false;

  Future<void> _onStarted(
    UniversalNfcSessionStarted event,
    Emitter<UniversalNfcSessionState> emit,
  ) async {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!isClosed && !_finished) add(UniversalNfcSessionPollRequested());
    });
    _finish(event, null);
  }

  Future<void> _onPoll(
    UniversalNfcSessionPollRequested event,
    Emitter<UniversalNfcSessionState> emit,
  ) async {
    if (_finished || state.confirming) {
      _finish(event, null);
      return;
    }
    final result = await _repository.payment(state.payment.paymentIntentId);
    if (isClosed || emit.isDone || _finished) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (payment) {
        emit(state.copyWith(payment: payment));
        if (payment.isApproved) {
          _succeed(emit, payment);
        } else if (payment.isRejected ||
            payment.isCancelled ||
            payment.isExpired ||
            payment.isFailed) {
          _fail(emit, payment);
        }
      },
      failure: (_) {},
    );
    _finish(event, null);
  }

  Future<void> _onConfirm(
    UniversalNfcSessionConfirmRequested event,
    Emitter<UniversalNfcSessionState> emit,
  ) async {
    if (_finished || !state.payment.isPendingNfcTap) {
      _finish(event, null);
      return;
    }
    emit(state.copyWith(confirming: true));
    final result = await _repository.confirm(state.payment.paymentIntentId);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (payment) {
        emit(state.copyWith(payment: payment, confirming: false));
        if (payment.isApproved || payment.approved == true) {
          _succeed(emit, payment);
        } else if (payment.isRejected || payment.isFailed) {
          _fail(emit, payment);
        }
      },
      failure: (error) => emit(
        state.copyWith(
          confirming: false,
          message: UserErrorMessage.from(error),
          effect: UniversalNfcSessionEffect.confirmFailed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, null);
  }

  Future<void> _onCancel(
    UniversalNfcSessionCancelRequested event,
    Emitter<UniversalNfcSessionState> emit,
  ) async {
    if (_finished) {
      _finish(event, null);
      return;
    }
    emit(state.copyWith(cancelling: true));
    await _repository.cancel(state.payment.paymentIntentId);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    _finished = true;
    _pollTimer?.cancel();
    emit(
      state.copyWith(
        cancelling: false,
        finished: true,
        effect: UniversalNfcSessionEffect.cancelled,
        effectSerial: state.effectSerial + 1,
      ),
    );
    _finish(event, null);
  }

  void _succeed(Emitter<UniversalNfcSessionState> emit, UniversalNfcPayment payment) {
    if (_finished) return;
    _finished = true;
    _pollTimer?.cancel();
    emit(
      state.copyWith(
        payment: payment,
        confirming: false,
        finished: true,
        effect: UniversalNfcSessionEffect.approved,
        effectSerial: state.effectSerial + 1,
      ),
    );
  }

  void _fail(Emitter<UniversalNfcSessionState> emit, UniversalNfcPayment payment) {
    if (_finished) return;
    _finished = true;
    _pollTimer?.cancel();
    final message =
        payment.message ?? NfcPaymentUi.rejectReasonMessage(payment.reason);
    emit(
      state.copyWith(
        payment: payment,
        confirming: false,
        finished: true,
        message: message,
        effect: UniversalNfcSessionEffect.failed,
        effectSerial: state.effectSerial + 1,
      ),
    );
  }

  void _finish(UniversalNfcSessionEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }

  @override
  Future<void> close() {
    _pollTimer?.cancel();
    return super.close();
  }
}

class UniversalNfcMethodsBloc
    extends Bloc<UniversalNfcMethodsEvent, UniversalNfcMethodsState> {
  UniversalNfcMethodsBloc(this._repository) : super(const UniversalNfcMethodsState()) {
    on<UniversalNfcMethodsLoadRequested>(_onLoad);
    on<UniversalNfcMethodsSetDefaultRequested>(
      _onSetDefault,
      transformer: droppable(),
    );
    on<UniversalNfcMethodsDeleteRequested>(_onDelete, transformer: droppable());
  }

  final UniversalNfcRepository _repository;

  Future<void> run(UniversalNfcMethodsEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onLoad(
    UniversalNfcMethodsLoadRequested event,
    Emitter<UniversalNfcMethodsState> emit,
  ) async {
    await _load(emit);
    _finish(event, null);
  }

  Future<void> _onSetDefault(
    UniversalNfcMethodsSetDefaultRequested event,
    Emitter<UniversalNfcMethodsState> emit,
  ) async {
    emit(state.copyWith(busyId: event.method.id));
    final result = await _repository.setDefaultPaymentMethod(event.method.id);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    await result.when(
      success: (_) async {
        emit(
          state.copyWith(
            clearBusy: true,
            notice: '${event.method.label} quedó predeterminada.',
            effect: UniversalNfcMethodsEffect.notice,
            effectSerial: state.effectSerial + 1,
          ),
        );
        await _load(emit);
      },
      failure: (error) async {
        emit(
          state.copyWith(
            clearBusy: true,
            notice: UserErrorMessage.from(error),
            effect: UniversalNfcMethodsEffect.failed,
            effectSerial: state.effectSerial + 1,
          ),
        );
      },
    );
    _finish(event, null);
  }

  Future<void> _onDelete(
    UniversalNfcMethodsDeleteRequested event,
    Emitter<UniversalNfcMethodsState> emit,
  ) async {
    emit(state.copyWith(busyId: event.method.id));
    final result = await _repository.deletePaymentMethod(event.method.id);
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    await result.when(
      success: (_) async {
        emit(
          state.copyWith(
            clearBusy: true,
            notice: 'Medio de pago eliminado.',
            effect: UniversalNfcMethodsEffect.notice,
            effectSerial: state.effectSerial + 1,
          ),
        );
        await _load(emit);
      },
      failure: (error) async {
        emit(
          state.copyWith(
            clearBusy: true,
            notice: UserErrorMessage.from(error),
            effect: UniversalNfcMethodsEffect.failed,
            effectSerial: state.effectSerial + 1,
          ),
        );
      },
    );
    _finish(event, null);
  }

  Future<void> _load(Emitter<UniversalNfcMethodsState> emit) async {
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _repository.paymentMethods();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (methods) => emit(
        state.copyWith(methods: methods, loading: false),
      ),
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _finish(UniversalNfcMethodsEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}

class AddPaymentMethodBloc
    extends Bloc<AddPaymentMethodEvent, AddPaymentMethodState> {
  AddPaymentMethodBloc(
    this._repository, {
    required PaymentsRepository payments,
    required MercadoPagoCardTokenizer tokenizer,
  }) : _payments = payments,
       _tokenizer = tokenizer,
       super(
         AddPaymentMethodState(
           identificationType: CountryRegistration.mercadoPagoIdentificationType(
             'CL',
           ),
         ),
       ) {
    on<AddPaymentMethodStarted>(_onStarted);
    on<AddPaymentMethodCountryChanged>(_onCountry);
    on<AddPaymentMethodIdentificationChanged>(_onIdentification);
    on<AddPaymentMethodDefaultChanged>(_onDefault);
    on<AddPaymentMethodSubmitRequested>(_onSubmit, transformer: droppable());
    on<AddPaymentMethodRetryRequested>(_onRetry);
  }

  final UniversalNfcRepository _repository;
  final PaymentsRepository _payments;
  final MercadoPagoCardTokenizer _tokenizer;

  Future<void> _onStarted(
    AddPaymentMethodStarted event,
    Emitter<AddPaymentMethodState> emit,
  ) async {
    try {
      final configResult = await _payments.config();
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      final resolved = configResult.when(
        success: (config) {
          emit(
            state.copyWith(assumedDefaultCountry: config.assumedDefaultCountry),
          );
          return config.tokenizerCountryCode ??
              CountryRegistration.countryCodeFromCurrency(config.currency);
        },
        failure: (_) => null,
      );
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      if (resolved != null && resolved.isNotEmpty) {
        emit(
          state.copyWith(
            countryCode: resolved,
            identificationType:
                CountryRegistration.mercadoPagoIdentificationType(resolved),
            resolvingCountry: false,
          ),
        );
      } else {
        emit(state.copyWith(resolvingCountry: false));
      }
    } catch (_) {
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      emit(state.copyWith(resolvingCountry: false));
    }
    _finish(event, null);
  }

  void _onCountry(
    AddPaymentMethodCountryChanged event,
    Emitter<AddPaymentMethodState> emit,
  ) {
    emit(
      state.copyWith(
        countryCode: event.countryCode,
        identificationType: CountryRegistration.mercadoPagoIdentificationType(
          event.countryCode,
        ),
      ),
    );
    _finish(event, null);
  }

  void _onIdentification(
    AddPaymentMethodIdentificationChanged event,
    Emitter<AddPaymentMethodState> emit,
  ) {
    emit(state.copyWith(identificationType: event.identificationType));
    _finish(event, null);
  }

  void _onDefault(
    AddPaymentMethodDefaultChanged event,
    Emitter<AddPaymentMethodState> emit,
  ) {
    emit(state.copyWith(setAsDefault: event.setAsDefault));
    _finish(event, null);
  }

  Future<void> _onSubmit(
    AddPaymentMethodSubmitRequested event,
    Emitter<AddPaymentMethodState> emit,
  ) async {
    if (state.submitting) {
      _finish(event, null);
      return;
    }
    emit(
      state.copyWith(
        step: AddPaymentMethodStep.validating,
        clearError: true,
        submitting: true,
      ),
    );
    try {
      final configResult = await _payments.config();
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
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
      final expiration = MercadoPagoCardExpiration.parse(event.month, event.year);
      final digits = event.number.replaceAll(RegExp(r'\D'), '');
      final brand = CardBrandDetector.detect(digits);
      final type = brand == CardBrand.visa ? 'visa' : 'mastercard';
      final last4 = digits.length >= 4
          ? digits.substring(digits.length - 4)
          : digits;
      final cardToken = await _tokenizer.createCardToken(
        publicKey: publicKey,
        cardNumber: event.number,
        securityCode: event.cvv,
        expirationMonth: expiration.month,
        expirationYear: expiration.year,
        cardholderName: event.holderName,
        identificationType: state.identificationType,
        identificationNumber: event.document.trim(),
      );
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      final result = await _repository.registerPaymentMethod(
        type: type,
        cardToken: cardToken,
        brand: type,
        last4: last4,
        expiryMonth: expiration.month,
        expiryYear: expiration.year,
        holderName: event.holderName.trim(),
        setAsDefault: state.setAsDefault,
        idempotencyKey: IdempotencyKey.generate(),
      );
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      result.when(
        success: (_) => emit(
          state.copyWith(
            step: AddPaymentMethodStep.success,
            submitting: false,
            effect: AddPaymentMethodEffect.saved,
            effectSerial: state.effectSerial + 1,
          ),
        ),
        failure: (error) {
          throw MercadoPagoTokenizationException(UserErrorMessage.from(error));
        },
      );
    } catch (error) {
      if (isClosed || emit.isDone) {
        _finish(event, null);
        return;
      }
      emit(
        state.copyWith(
          step: AddPaymentMethodStep.error,
          submitting: false,
          errorMessage: MercadoPagoTokenizationException.fromObject(error).message,
          effect: AddPaymentMethodEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      );
    }
    _finish(event, null);
  }

  void _onRetry(
    AddPaymentMethodRetryRequested event,
    Emitter<AddPaymentMethodState> emit,
  ) {
    emit(
      state.copyWith(
        step: AddPaymentMethodStep.form,
        submitting: false,
        clearError: true,
      ),
    );
    _finish(event, null);
  }

  void _finish(AddPaymentMethodEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}

class KidsNfcApprovalsBloc
    extends Bloc<KidsNfcApprovalsEvent, KidsNfcApprovalsState> {
  KidsNfcApprovalsBloc(this._repository) : super(const KidsNfcApprovalsState()) {
    on<KidsNfcApprovalsLoadRequested>(_onLoad);
    on<KidsNfcApprovalRequested>(_onApprove, transformer: droppable());
    on<KidsNfcRejectionRequested>(_onReject, transformer: droppable());
  }

  final UniversalNfcRepository _repository;

  Future<void> run(KidsNfcApprovalsEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onLoad(
    KidsNfcApprovalsLoadRequested event,
    Emitter<KidsNfcApprovalsState> emit,
  ) async {
    await _load(emit);
    _finish(event, null);
  }

  Future<void> _onApprove(
    KidsNfcApprovalRequested event,
    Emitter<KidsNfcApprovalsState> emit,
  ) async {
    emit(state.copyWith(actionId: event.item.paymentIntentId));
    final result = await _repository.approveKidsPayment(
      event.item.paymentIntentId,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    await result.when(
      success: (_) async {
        emit(
          state.copyWith(
            clearAction: true,
            notice: 'Pago de ${event.item.kidName} autorizado.',
            effect: KidsNfcApprovalsEffect.notice,
            effectSerial: state.effectSerial + 1,
          ),
        );
        await _load(emit);
      },
      failure: (error) async {
        emit(
          state.copyWith(
            clearAction: true,
            notice: UserErrorMessage.from(error),
            effect: KidsNfcApprovalsEffect.failed,
            effectSerial: state.effectSerial + 1,
          ),
        );
      },
    );
    _finish(event, null);
  }

  Future<void> _onReject(
    KidsNfcRejectionRequested event,
    Emitter<KidsNfcApprovalsState> emit,
  ) async {
    emit(state.copyWith(actionId: event.item.paymentIntentId));
    final result = await _repository.rejectKidsPayment(
      event.item.paymentIntentId,
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    await result.when(
      success: (_) async {
        emit(
          state.copyWith(
            clearAction: true,
            notice: 'Pago rechazado.',
            effect: KidsNfcApprovalsEffect.notice,
            effectSerial: state.effectSerial + 1,
          ),
        );
        await _load(emit);
      },
      failure: (error) async {
        emit(
          state.copyWith(
            clearAction: true,
            notice: UserErrorMessage.from(error),
            effect: KidsNfcApprovalsEffect.failed,
            effectSerial: state.effectSerial + 1,
          ),
        );
      },
    );
    _finish(event, null);
  }

  Future<void> _load(Emitter<KidsNfcApprovalsState> emit) async {
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _repository.kidsApprovals();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(state.copyWith(items: items, loading: false)),
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _finish(KidsNfcApprovalsEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}
