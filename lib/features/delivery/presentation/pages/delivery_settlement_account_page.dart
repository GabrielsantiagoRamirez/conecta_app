import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../catalogs/data/catalog_repository.dart';
import '../../../catalogs/data/settlement_catalog_seed.dart';
import '../../../catalogs/domain/entities/settlement_catalog.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import '../bloc/delivery_settlement_account_bloc.dart';

class DeliverySettlementAccountPage extends StatelessWidget {
  const DeliverySettlementAccountPage({super.key, this.profile});

  final DeliveryProfile? profile;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => DeliverySettlementAccountBloc(
      getIt<DeliveryRepository>(),
      catalogRepository: getIt<CatalogRepository>(),
      profileRepository: getIt<ProfileRepository>(),
    )..add(DeliverySettlementAccountStarted()),
    child: const _DeliverySettlementAccountForm(),
  );
}

class _DeliverySettlementAccountForm extends StatefulWidget {
  const _DeliverySettlementAccountForm();

  @override
  State<_DeliverySettlementAccountForm> createState() =>
      _DeliverySettlementAccountFormState();
}

class _DeliverySettlementAccountFormState
    extends State<_DeliverySettlementAccountForm> {
  final _formKey = GlobalKey<FormState>();
  final _accountNumber = TextEditingController();
  final _holderName = TextEditingController();
  final _documentNumber = TextEditingController();
  final _phoneNumber = TextEditingController();
  final _walletIdentifier = TextEditingController();

  DeliverySettlementAccountState get form =>
      context.read<DeliverySettlementAccountBloc>().state;

  @override
  void dispose() {
    _accountNumber.dispose();
    _holderName.dispose();
    _documentNumber.dispose();
    _phoneNumber.dispose();
    _walletIdentifier.dispose();
    super.dispose();
  }

  List<({String value, String label})> get _accountTypeOptions =>
      SettlementCatalogSeed.accountTypesFor(form.countryCode ?? 'CO');

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<
      DeliverySettlementAccountBloc,
      DeliverySettlementAccountState
    >(
      listenWhen: (previous, current) =>
          previous.noticeNonce != current.noticeNonce,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null || notice.isEmpty) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, _) => _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    if (form.loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cuenta de liquidación')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (form.countryUnsupported) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cuenta de liquidación')),
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: CiervoErrorState(
            title: 'País no disponible',
            description:
                form.errorMessage ??
                'No podemos configurar liquidaciones en tu país.',
            onRetry: () => context.read<DeliverySettlementAccountBloc>().add(
              DeliverySettlementAccountStarted(),
            ),
          ),
        ),
      );
    }

    if (form.methods.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cuenta de liquidación')),
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: CiervoEmptyState(
            title: 'Sin métodos disponibles',
            description:
                form.errorMessage ??
                'No hay métodos de liquidación para tu país en este momento.',
            icon: Icons.account_balance_outlined,
            actionLabel: 'Reintentar',
            onAction: () => context.read<DeliverySettlementAccountBloc>().add(
              DeliverySettlementAccountStarted(),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta de liquidación')),
      body: AbsorbPointer(
        absorbing: form.saving,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (form.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Text(
                    form.errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (form.current != null)
                _StatusCard(
                  details: form.current!,
                  countryCode: form.countryCode,
                ),
              CiervoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Política de pagos',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(form.policy.policyMessage),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      form.policy.securityMessage,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (form.countries.length > 1)
                DropdownButtonFormField<String>(
                  value: form.countryCode,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'País'),
                  items: form.countries
                      .map(
                        (country) => DropdownMenuItem(
                          value: country.code,
                          child: Text(
                            _countryDisplayName(country),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    context.read<DeliverySettlementAccountBloc>().add(
                      DeliverySettlementCountryChanged(value),
                    );
                  },
                )
              else if (form.countryCode != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.public),
                  title: const Text('País'),
                  subtitle: Text(_countryLabel()),
                ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                value: form.methodCode,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Método de liquidación',
                ),
                items: form.methods
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.code,
                        child: Text(item.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (value) => context
                    .read<DeliverySettlementAccountBloc>()
                    .add(DeliverySettlementMethodChanged(value)),
                validator: (value) =>
                    value == null ? 'Selecciona un método' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              ..._buildDynamicFields(),
              const SizedBox(height: AppSpacing.lg),
              CiervoButton(
                label: form.saving ? 'Guardando…' : 'Guardar cuenta',
                icon: Icons.account_balance_outlined,
                state: form.saving
                    ? CiervoButtonState.loading
                    : CiervoButtonState.normal,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _countryDisplayName(SettlementCountry country) {
    final name = country.name.trim().isEmpty || country.name == country.code
        ? CountryRegistration.countryLabel(country.code)
        : country.name;
    final currency = country.currency;
    return currency == null || currency.isEmpty ? name : '$name ($currency)';
  }

  String _countryLabel() {
    final match = form.countries
        .where((c) => c.code == form.countryCode)
        .firstOrNull;
    if (match != null) return _countryDisplayName(match);
    return CountryRegistration.countryLabel(form.countryCode ?? '');
  }

  List<Widget> _buildDynamicFields() {
    final method = form.selectedMethod;
    if (method == null) return const [];

    final fields = method.requiredFields.isNotEmpty
        ? method.requiredFields
        : _defaultFieldsForMethod(method.code);

    return fields.map(_fieldWidget).whereType<Widget>().toList();
  }

  List<String> _defaultFieldsForMethod(String code) {
    final key = code.toUpperCase().replaceAll(' ', '_');
    if (key.contains('BANK')) {
      return const [
        'bankId',
        'accountType',
        'accountNumber',
        'holderName',
        'documentNumber',
      ];
    }
    return const ['phoneNumber', 'holderName', 'documentNumber'];
  }

  Widget? _fieldWidget(String field) {
    final key = field.toLowerCase();
    switch (key) {
      case 'bankid':
        if (form.banks.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              'No hay bancos disponibles para ${_countryLabel()}.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: DropdownButtonFormField<String>(
            value: form.bankId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: DisplayLabels.settlementFieldLabel(
                field,
                countryCode: form.countryCode,
              ),
            ),
            items: form.banks
                .map(
                  (bank) => DropdownMenuItem(
                    value: bank.id,
                    child: Text(bank.name, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (value) => context
                .read<DeliverySettlementAccountBloc>()
                .add(DeliverySettlementBankChanged(value)),
            validator: (value) => value == null ? 'Selecciona un banco' : null,
          ),
        );
      case 'accounttype':
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: DropdownButtonFormField<String>(
            value: form.accountType,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: DisplayLabels.settlementFieldLabel(
                field,
                countryCode: form.countryCode,
              ),
            ),
            items: _accountTypeOptions
                .map(
                  (option) => DropdownMenuItem(
                    value: option.value,
                    child: Text(option.label, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (value) => context
                .read<DeliverySettlementAccountBloc>()
                .add(DeliverySettlementAccountTypeChanged(value)),
            validator: (value) =>
                value == null ? 'Selecciona el tipo de cuenta' : null,
          ),
        );
      case 'accountnumber':
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: TextFormField(
            controller: _accountNumber,
            decoration: InputDecoration(
              labelText: DisplayLabels.settlementFieldLabel(
                field,
                countryCode: form.countryCode,
              ),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Ingresa el número de cuenta'
                : null,
          ),
        );
      case 'holdername':
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: TextFormField(
            controller: _holderName,
            decoration: InputDecoration(
              labelText: DisplayLabels.settlementFieldLabel(
                field,
                countryCode: form.countryCode,
              ),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Ingresa el nombre del titular'
                : null,
          ),
        );
      case 'documentnumber':
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: TextFormField(
            controller: _documentNumber,
            decoration: InputDecoration(
              labelText: DisplayLabels.settlementFieldLabel(
                field,
                countryCode: form.countryCode,
              ),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? form.countryCode?.toUpperCase() == 'CL'
                      ? 'Ingresa el RUT'
                      : 'Ingresa el documento'
                : null,
          ),
        );
      case 'phonenumber':
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: TextFormField(
            controller: _phoneNumber,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: DisplayLabels.settlementFieldLabel(
                field,
                countryCode: form.countryCode,
              ),
              hintText: form.countryCode?.toUpperCase() == 'CL'
                  ? '+56 9 XXXX XXXX'
                  : '+57 3XX XXX XXXX',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Ingresa el teléfono'
                : null,
          ),
        );
      case 'walletidentifier':
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: TextFormField(
            controller: _walletIdentifier,
            decoration: InputDecoration(
              labelText: DisplayLabels.settlementFieldLabel(
                field,
                countryCode: form.countryCode,
              ),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Ingresa el identificador de billetera'
                : null,
          ),
        );
      default:
        return null;
    }
  }

  Future<void> _save() async {
    final current = form;
    if (!_formKey.currentState!.validate() ||
        current.methodCode == null ||
        current.countryCode == null) {
      return;
    }

    final method = current.selectedMethod;
    final fields = method?.requiredFields.isNotEmpty == true
        ? method!.requiredFields
        : _defaultFieldsForMethod(current.methodCode!);

    String? pick(String name) {
      if (!fields.any((field) => field.toLowerCase() == name)) return null;
      return switch (name) {
        'bankid' => current.bankId,
        'accounttype' => current.accountType,
        'accountnumber' => _accountNumber.text.trim(),
        'holdername' => _holderName.text.trim(),
        'documentnumber' => _documentNumber.text.trim(),
        'phonenumber' => _phoneNumber.text.trim(),
        'walletidentifier' => _walletIdentifier.text.trim(),
        _ => null,
      };
    }

    context.read<DeliverySettlementAccountBloc>().add(
      DeliverySettlementSaveRequested(
        DeliverySettlementAccount(
          countryCode: current.countryCode!,
          settlementMethod: current.methodCode!,
          bankId: pick('bankid'),
          accountType: pick('accounttype'),
          accountNumber: pick('accountnumber'),
          holderName: pick('holdername'),
          documentNumber: pick('documentnumber'),
          phoneNumber: pick('phonenumber'),
          walletIdentifier: pick('walletidentifier'),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.details, required this.countryCode});

  final DeliverySettlementAccountDetails details;
  final String? countryCode;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: CiervoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DisplayLabels.settlementStatus(details.status),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (details.rejectionReason != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('Motivo: ${details.rejectionReason}'),
          ],
          if (details.bankName != null) Text('Banco: ${details.bankName}'),
          if (details.accountType != null)
            Text(
              'Tipo: ${DisplayLabels.settlementAccountType(details.accountType, countryCode: countryCode)}',
            ),
          if (details.maskedAccountNumber != null)
            Text('Cuenta: ${details.maskedAccountNumber}'),
          if (details.maskedPhone != null)
            Text('Teléfono: ${details.maskedPhone}'),
          if (details.maskedMercadoPago != null)
            Text('Mercado Pago: ${details.maskedMercadoPago}'),
        ],
      ),
    ),
  );
}
