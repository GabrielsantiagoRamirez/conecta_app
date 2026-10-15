// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/card_brand_detector.dart';
import '../../../../core/utils/card_validator.dart';
import '../../../../shared/widgets/card_number_field.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../family_payments/data/services/mercado_pago_card_tokenizer.dart';
import '../../../payments/domain/entities/payment_config.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import '../../domain/repositories/universal_nfc_repository.dart';
import '../bloc/universal_nfc_bloc.dart';

class AddPaymentMethodPage extends StatelessWidget {
  const AddPaymentMethodPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AddPaymentMethodBloc(
        getIt<UniversalNfcRepository>(),
        payments: getIt<PaymentsRepository>(),
        tokenizer: getIt<MercadoPagoCardTokenizer>(),
      )..add(AddPaymentMethodStarted()),
      child: const _AddPaymentMethodView(),
    );
  }
}

class _AddPaymentMethodView extends StatefulWidget {
  const _AddPaymentMethodView();

  @override
  State<_AddPaymentMethodView> createState() => _AddPaymentMethodViewState();
}

class _AddPaymentMethodViewState extends State<_AddPaymentMethodView> {
  final _numberController = TextEditingController();
  final _cvvController = TextEditingController();
  final _nameController = TextEditingController();
  final _monthController = TextEditingController();
  final _yearController = TextEditingController();
  final _documentController = TextEditingController();
  final _monthFocus = FocusNode();
  final _yearFocus = FocusNode();
  final _cvvFocus = FocusNode();
  bool _obscureCvv = true;

  @override
  void dispose() {
    _numberController.dispose();
    _cvvController.dispose();
    _nameController.dispose();
    _monthController.dispose();
    _yearController.dispose();
    _documentController.dispose();
    _monthFocus.dispose();
    _yearFocus.dispose();
    _cvvFocus.dispose();
    super.dispose();
  }

  void _onMonthChanged(String value) {
    if (value.replaceAll(RegExp(r'\D'), '').length == 2) {
      _yearFocus.requestFocus();
    }
  }

  void _onYearChanged(String value) {
    if (value.replaceAll(RegExp(r'\D'), '').length == 2) {
      _cvvFocus.requestFocus();
    }
  }

  String? _validateForm() {
    final numberError = CardValidator.validateCardNumber(_numberController.text);
    if (numberError != null) return numberError;
    try {
      MercadoPagoCardExpiration.parse(
        _monthController.text,
        _yearController.text,
      );
    } catch (error) {
      return MercadoPagoTokenizationException.fromObject(error).message;
    }
    final cvvError = CardValidator.validateCvv(_cvvController.text);
    if (cvvError != null) return cvvError;
    final nameError = CardValidator.validateHolderName(_nameController.text);
    if (nameError != null) return nameError;
    if (_documentController.text.trim().isEmpty) {
      return 'Ingresa el documento del titular.';
    }
    final brand = CardBrandDetector.detect(_numberController.text);
    if (brand == CardBrand.unknown) {
      return 'Solo Visa o Mastercard.';
    }
    return null;
  }

  void _submit() {
    final bloc = context.read<AddPaymentMethodBloc>();
    if (bloc.state.submitting) return;
    final validationError = _validateForm();
    if (validationError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(validationError)));
      return;
    }
    bloc.add(
      AddPaymentMethodSubmitRequested(
        number: _numberController.text,
        cvv: _cvvController.text,
        holderName: _nameController.text,
        month: _monthController.text,
        year: _yearController.text,
        document: _documentController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AddPaymentMethodBloc, AddPaymentMethodState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) async {
        if (state.effect != AddPaymentMethodEffect.saved) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tarjeta tokenizada y guardada.')),
        );
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (context.mounted) Navigator.of(context).pop(true);
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Agregar tarjeta')),
          body: switch (state.step) {
            AddPaymentMethodStep.validating => _statusView(
              context,
              title: 'Tokenizando…',
              subtitle:
                  'Mercado Pago recibe el número. Ciervo solo guarda token, marca y últimos 4.',
            ),
            AddPaymentMethodStep.success => _statusView(
              context,
              title: 'Tarjeta agregada',
              subtitle: 'Quedó lista como medio de pago (Visa/Mastercard).',
              success: true,
            ),
            AddPaymentMethodStep.error => _errorView(context, state),
            AddPaymentMethodStep.form => _formView(context, state),
          },
        );
      },
    );
  }

  Widget _statusView(
    BuildContext context, {
    required String title,
    required String subtitle,
    bool success = false,
  }) {
    return Center(
      child: Padding(
        padding: pagePaddingOf(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              success ? Icons.check_circle_outline : Icons.lock_outline,
              size: 56,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Text(subtitle, textAlign: TextAlign.center),
            if (!success) ...[
              const SizedBox(height: AppSpacing.lg),
              const CircularProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _errorView(BuildContext context, AddPaymentMethodState state) {
    return Padding(
      padding: pagePaddingOf(context),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            state.errorMessage ?? 'No pudimos guardar la tarjeta.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          CiervoButton(
            label: 'Reintentar',
            onPressed: () => context.read<AddPaymentMethodBloc>().add(
              AddPaymentMethodRetryRequested(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _formView(BuildContext context, AddPaymentMethodState state) {
    final bloc = context.read<AddPaymentMethodBloc>();
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: pagePaddingOf(context),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxContentWidthOf(context)),
          child: CiervoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Visa o Mastercard. El plástico NFC de Ciervo no lleva este número: '
                  'solo un UID. El cobro usa el token de Mercado Pago, no el Point como si fuera esta tarjeta.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (state.assumedDefaultCountry) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    PaymentConfig.assumedCountryUserMessage,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                DropdownButtonFormField<String>(
                  key: ValueKey('country-${state.countryCode}'),
                  value: CountryRegistration.paymentCountryCodes.contains(
                    state.countryCode,
                  )
                      ? state.countryCode
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'País de la tarjeta / Mercado Pago',
                    prefixIcon: Icon(Icons.public),
                  ),
                  items: CountryRegistration.paymentCountryCodes
                      .map(
                        (code) => DropdownMenuItem(
                          value: code,
                          child: Text(
                            '${CountryRegistration.countryLabel(code)} '
                            '(${CountryRegistration.currencyForCountry(code)})',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: state.resolvingCountry || state.submitting
                      ? null
                      : (value) {
                          if (value != null) {
                            bloc.add(AddPaymentMethodCountryChanged(value));
                          }
                        },
                ),
                const SizedBox(height: AppSpacing.md),
                CardNumberField(
                  controller: _numberController,
                  onComplete: () => _monthFocus.requestFocus(),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _monthController,
                        focusNode: _monthFocus,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        onChanged: _onMonthChanged,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(2),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Mes',
                          hintText: 'MM',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TextField(
                        controller: _yearController,
                        focusNode: _yearFocus,
                        keyboardType: TextInputType.number,
                        onChanged: _onYearChanged,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(2),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Año',
                          hintText: 'AA',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _cvvController,
                  focusNode: _cvvFocus,
                  obscureText: _obscureCvv,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: InputDecoration(
                    labelText: 'CVV',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureCvv = !_obscureCvv),
                      icon: Icon(
                        _obscureCvv
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del titular',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  key: ValueKey(
                    'doc-${state.countryCode}-${state.identificationType}',
                  ),
                  value:
                      CountryRegistration.adultDocumentOptions(state.countryCode)
                          .any(
                            (option) => option.code == state.identificationType,
                          )
                      ? state.identificationType
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de documento',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  items: CountryRegistration.adultDocumentOptions(
                    state.countryCode,
                  )
                      .map(
                        (option) => DropdownMenuItem(
                          value: option.code,
                          child: Text(option.label),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      bloc.add(AddPaymentMethodIdentificationChanged(value));
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _documentController,
                  decoration: InputDecoration(
                    labelText: 'Documento del titular',
                    prefixIcon: const Icon(Icons.numbers_outlined),
                    helperText: CountryRegistration.documentHelperText(
                      state.countryCode,
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usar como predeterminada'),
                  value: state.setAsDefault,
                  onChanged: (value) =>
                      bloc.add(AddPaymentMethodDefaultChanged(value)),
                ),
                const SizedBox(height: AppSpacing.md),
                CiervoButton(
                  label: 'Tokenizar y guardar',
                  icon: Icons.lock_outline,
                  state: state.submitting
                      ? CiervoButtonState.loading
                      : CiervoButtonState.normal,
                  onPressed: state.submitting || state.assumedDefaultCountry
                      ? null
                      : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
