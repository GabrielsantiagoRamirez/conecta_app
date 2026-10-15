import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../catalogs/data/catalog_repository.dart';
import '../../../catalogs/data/settlement_catalog_seed.dart';
import '../../../catalogs/domain/entities/settlement_catalog.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import 'delivery_settlement_account_event.dart';
import 'delivery_settlement_account_state.dart';

export 'delivery_settlement_account_event.dart';
export 'delivery_settlement_account_state.dart';

class DeliverySettlementAccountBloc
    extends
        Bloc<DeliverySettlementAccountEvent, DeliverySettlementAccountState> {
  DeliverySettlementAccountBloc(
    this._delivery, {
    required CatalogRepository catalogRepository,
    required ProfileRepository profileRepository,
  }) : _catalog = catalogRepository,
       _profileRepository = profileRepository,
       super(const DeliverySettlementAccountState()) {
    on<DeliverySettlementAccountStarted>(
      _onStarted,
      transformer: restartable(),
    );
    on<DeliverySettlementCountryChanged>(
      _onCountryChanged,
      transformer: restartable(),
    );
    on<DeliverySettlementMethodChanged>(_onMethodChanged);
    on<DeliverySettlementBankChanged>(_onBankChanged);
    on<DeliverySettlementAccountTypeChanged>(_onAccountTypeChanged);
    on<DeliverySettlementSaveRequested>(_onSave, transformer: droppable());
  }

  final DeliveryRepository _delivery;
  final CatalogRepository _catalog;
  final ProfileRepository _profileRepository;
  int _noticeNonce = 0;

  void _onMethodChanged(
    DeliverySettlementMethodChanged event,
    Emitter<DeliverySettlementAccountState> emit,
  ) {
    emit(
      state.copyWith(
        methodCode: event.methodCode,
        clearMethod: event.methodCode == null,
        clearBank: true,
      ),
    );
  }

  void _onBankChanged(
    DeliverySettlementBankChanged event,
    Emitter<DeliverySettlementAccountState> emit,
  ) {
    emit(state.copyWith(bankId: event.bankId, clearBank: event.bankId == null));
  }

  void _onAccountTypeChanged(
    DeliverySettlementAccountTypeChanged event,
    Emitter<DeliverySettlementAccountState> emit,
  ) {
    emit(
      state.copyWith(
        accountType: event.accountType,
        clearAccountType: event.accountType == null,
      ),
    );
  }

  Future<void> _onStarted(
    DeliverySettlementAccountStarted event,
    Emitter<DeliverySettlementAccountState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          loading: true,
          clearError: true,
          countryUnsupported: false,
        ),
      );

      final profileResult = await _profileRepository.getMe();
      if (isClosed || emit.isDone) return;
      var countryCode = profileResult.when(
        success: (profile) => profile.countryCode?.trim(),
        failure: (_) => null,
      );

      final countriesResult = await _catalog.settlementCountries();
      if (isClosed || emit.isDone) return;
      final accountResult = await _delivery.settlementAccount();
      if (isClosed || emit.isDone) return;

      var countries = state.countries;
      var unsupported = false;
      String? error;
      countriesResult.when(
        success: (value) {
          countries = value;
          if ((countryCode ?? '').isEmpty) {
            countryCode = value.isNotEmpty ? value.first.code : 'CO';
          }
          if (value.isNotEmpty && !value.any((c) => c.code == countryCode)) {
            unsupported = true;
            error =
                'Tu país no está disponible para configurar liquidaciones todavía.';
          }
        },
        failure: (failure) {
          if ((countryCode ?? '').isEmpty) countryCode = 'CO';
          countries = SettlementCatalogSeed.countries;
          error = UserErrorMessage.from(failure);
        },
      );

      final resolvedCountry = countryCode ?? 'CO';
      if (unsupported) {
        emit(
          state.copyWith(
            loading: false,
            countryUnsupported: true,
            countries: countries,
            countryCode: resolvedCountry,
            errorMessage: error,
          ),
        );
        return;
      }

      final banksResult = await _catalog.banks(country: resolvedCountry);
      if (isClosed || emit.isDone) return;
      final methodsResult = await _catalog.settlementMethods(
        country: resolvedCountry,
      );
      if (isClosed || emit.isDone) return;
      final policyResult = await _catalog.settlementPolicy(
        country: resolvedCountry,
      );
      if (isClosed || emit.isDone) return;

      DeliverySettlementAccountDetails? current;
      accountResult.when(
        success: (value) => current = value,
        failure: (failure) => error = UserErrorMessage.from(failure),
      );

      var banks = state.banks;
      banksResult.when(
        success: (value) => banks = value,
        failure: (failure) {
          banks = SettlementCatalogSeed.banksFor(resolvedCountry);
          error ??= UserErrorMessage.from(failure);
        },
      );

      var methods = state.methods;
      String? methodCode;
      methodsResult.when(
        success: (value) {
          methods = value;
          methodCode =
              current?.settlementMethod ??
              (value.isNotEmpty ? value.first.code : null);
        },
        failure: (failure) {
          methods = SettlementCatalogSeed.methodsFor(resolvedCountry);
          methodCode =
              current?.settlementMethod ??
              (methods.isNotEmpty ? methods.first.code : null);
          error ??= UserErrorMessage.from(failure);
        },
      );

      final policy = policyResult.when(
        success: (value) => value,
        failure: (_) => SettlementPolicy.fallback,
      );
      final applied = _applyCurrent(current, banks);

      emit(
        state.copyWith(
          loading: false,
          countries: countries,
          banks: banks,
          methods: methods,
          policy: policy,
          countryCode: resolvedCountry,
          methodCode: methodCode,
          clearMethod: methodCode == null,
          bankId: applied.bankId,
          clearBank: applied.bankId == null,
          accountType: applied.accountType,
          clearAccountType: applied.accountType == null,
          current: current,
          clearCurrent: current == null,
          errorMessage: error,
          clearError: error == null,
          countryUnsupported: false,
        ),
      );
    } finally {
      if (event.completer != null && !event.completer!.isCompleted) {
        event.completer!.complete();
      }
    }
  }

  Future<void> _onCountryChanged(
    DeliverySettlementCountryChanged event,
    Emitter<DeliverySettlementAccountState> emit,
  ) async {
    if (event.countryCode == state.countryCode) return;
    emit(
      state.copyWith(
        countryCode: event.countryCode,
        loading: true,
        clearBank: true,
        clearMethod: true,
        banks: const [],
        methods: const [],
      ),
    );
    final banksResult = await _catalog.banks(country: event.countryCode);
    if (isClosed || emit.isDone) return;
    final methodsResult = await _catalog.settlementMethods(
      country: event.countryCode,
    );
    if (isClosed || emit.isDone) return;
    final policyResult = await _catalog.settlementPolicy(
      country: event.countryCode,
    );
    if (isClosed || emit.isDone) return;

    String? error;
    var banks = const <BankOption>[];
    banksResult.when(
      success: (value) => banks = value,
      failure: (failure) {
        banks = SettlementCatalogSeed.banksFor(event.countryCode);
        error = UserErrorMessage.from(failure);
      },
    );
    var methods = const <SettlementMethodOption>[];
    String? methodCode;
    methodsResult.when(
      success: (value) {
        methods = value;
        methodCode = value.isNotEmpty ? value.first.code : null;
      },
      failure: (failure) {
        methods = SettlementCatalogSeed.methodsFor(event.countryCode);
        methodCode = methods.isNotEmpty ? methods.first.code : null;
        error = UserErrorMessage.from(failure);
      },
    );
    final policy = policyResult.when(
      success: (value) => value,
      failure: (_) => SettlementPolicy.fallback,
    );
    emit(
      state.copyWith(
        loading: false,
        banks: banks,
        methods: methods,
        policy: policy,
        methodCode: methodCode,
        clearMethod: methodCode == null,
        clearAccountType: true,
        errorMessage: error,
        clearError: error == null,
      ),
    );
  }

  ({String? accountType, String? bankId}) _applyCurrent(
    DeliverySettlementAccountDetails? current,
    List<BankOption> banks,
  ) {
    if (current == null) return (accountType: null, bankId: null);
    String? bankId;
    if (current.bankName != null && banks.isNotEmpty) {
      final bankName = current.bankName!.toLowerCase();
      bankId = banks
          .where((bank) => bank.name.toLowerCase() == bankName)
          .map((bank) => bank.id)
          .firstOrNull;
    }
    return (accountType: current.accountType, bankId: bankId);
  }

  Future<void> _onSave(
    DeliverySettlementSaveRequested event,
    Emitter<DeliverySettlementAccountState> emit,
  ) async {
    emit(state.copyWith(saving: true));
    final result = await _delivery.updateSettlementAccount(event.account);
    if (isClosed || emit.isDone) return;
    var failed = false;
    String? message;
    result.when(
      success: (_) {},
      failure: (error) {
        failed = true;
        message = UserErrorMessage.from(error);
      },
    );
    if (failed) {
      emit(state.copyWith(saving: false));
      if (isClosed || emit.isDone) return;
      emit(state.copyWith(notice: message, noticeNonce: ++_noticeNonce));
      return;
    }
    emit(
      state.copyWith(
        saving: false,
        notice:
            'Tu cuenta fue enviada a revisión. Te avisaremos cuando sea aprobada.',
        noticeNonce: ++_noticeNonce,
      ),
    );
    if (isClosed || emit.isDone) return;
    await _onStarted(DeliverySettlementAccountStarted(), emit);
  }
}
