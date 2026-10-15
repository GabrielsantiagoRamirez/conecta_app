import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/country/country_registration.dart';
import '../../core/di/service_locator.dart';
import '../../features/exchange/data/exchange_rate_repository.dart';
import '../../features/exchange/presentation/bloc/currency_catalog_bloc.dart';

/// Monedas admitidas — cargadas desde `/api/catalogs/currencies`.
class CurrencySelector extends StatelessWidget {
  const CurrencySelector({
    required this.value,
    required this.onChanged,
    this.countryCode,
    super.key,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? countryCode;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CurrencyCatalogBloc(getIt<ExchangeRateRepository>())
        ..add(const CurrencyCatalogLoad()),
      child: _CurrencyDropdown(
        value: value,
        onChanged: onChanged,
        countryCode: countryCode,
      ),
    );
  }
}

class _CurrencyDropdown extends StatelessWidget {
  const _CurrencyDropdown({
    required this.value,
    required this.onChanged,
    required this.countryCode,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? countryCode;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CurrencyCatalogBloc, CurrencyCatalogState>(
      builder: (context, state) {
        final suggested = defaultCurrencyForCountry(countryCode);
        final selected = state.currencies.contains(value) ? value : suggested;
        return DropdownButtonFormField<String>(
          value: selected,
          decoration: InputDecoration(
            labelText: state.loading ? 'Moneda (cargando…)' : 'Moneda',
            prefixIcon: const Icon(Icons.payments_outlined),
          ),
          items: state.currencies
              .map(
                (code) =>
                    DropdownMenuItem(value: code, child: Text(_label(code))),
              )
              .toList(),
          onChanged: state.loading
              ? null
              : (selectedCode) {
                  if (selectedCode != null) onChanged(selectedCode);
                },
        );
      },
    );
  }

  static String _label(String code) => switch (code) {
    'COP' => 'Peso colombiano (COP)',
    'CLP' => 'Peso chileno (CLP)',
    'MXN' => 'Peso mexicano (MXN)',
    'PEN' => 'Sol peruano (PEN)',
    'ARS' => 'Peso argentino (ARS)',
    'USD' => 'Dólar (USD)',
    _ => code,
  };
}

String defaultCurrencyForCountry(String? countryCode) =>
    CountryRegistration.currencyForCountry(countryCode ?? 'CO');

/// Alias legacy para imports existentes.
const kSupportedCurrencies = ['COP', 'CLP', 'MXN', 'PEN', 'ARS', 'USD'];
