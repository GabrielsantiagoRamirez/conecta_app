import '../../../catalogs/data/catalog_repository.dart';
import '../../../catalogs/domain/entities/settlement_catalog.dart';
import '../../domain/entities/delivery_models.dart';

class DeliverySettlementAccountState {
  const DeliverySettlementAccountState({
    this.loading = true,
    this.saving = false,
    this.errorMessage,
    this.countryUnsupported = false,
    this.countries = const [],
    this.banks = const [],
    this.methods = const [],
    this.policy = SettlementPolicy.fallback,
    this.countryCode,
    this.methodCode,
    this.bankId,
    this.accountType,
    this.current,
    this.notice,
    this.noticeNonce = 0,
  });

  final bool loading;
  final bool saving;
  final String? errorMessage;
  final bool countryUnsupported;
  final List<SettlementCountry> countries;
  final List<BankOption> banks;
  final List<SettlementMethodOption> methods;
  final SettlementPolicy policy;
  final String? countryCode;
  final String? methodCode;
  final String? bankId;
  final String? accountType;
  final DeliverySettlementAccountDetails? current;
  final String? notice;
  final int noticeNonce;

  SettlementMethodOption? get selectedMethod {
    final code = methodCode;
    if (code == null) return null;
    for (final method in methods) {
      if (method.code == code) return method;
    }
    return null;
  }

  DeliverySettlementAccountState copyWith({
    bool? loading,
    bool? saving,
    String? errorMessage,
    bool clearError = false,
    bool? countryUnsupported,
    List<SettlementCountry>? countries,
    List<BankOption>? banks,
    List<SettlementMethodOption>? methods,
    SettlementPolicy? policy,
    String? countryCode,
    String? methodCode,
    bool clearMethod = false,
    String? bankId,
    bool clearBank = false,
    String? accountType,
    bool clearAccountType = false,
    DeliverySettlementAccountDetails? current,
    bool clearCurrent = false,
    String? notice,
    int? noticeNonce,
  }) => DeliverySettlementAccountState(
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    countryUnsupported: countryUnsupported ?? this.countryUnsupported,
    countries: countries ?? this.countries,
    banks: banks ?? this.banks,
    methods: methods ?? this.methods,
    policy: policy ?? this.policy,
    countryCode: countryCode ?? this.countryCode,
    methodCode: clearMethod ? null : methodCode ?? this.methodCode,
    bankId: clearBank ? null : bankId ?? this.bankId,
    accountType: clearAccountType ? null : accountType ?? this.accountType,
    current: clearCurrent ? null : current ?? this.current,
    notice: notice ?? this.notice,
    noticeNonce: noticeNonce ?? this.noticeNonce,
  );
}
