import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/exchange_rate_repository.dart';

sealed class CurrencyCatalogEvent {
  const CurrencyCatalogEvent();
}

final class CurrencyCatalogLoad extends CurrencyCatalogEvent {
  const CurrencyCatalogLoad();
}

class CurrencyCatalogState {
  const CurrencyCatalogState({
    this.loading = true,
    this.currencies = const ['COP', 'CLP', 'USD'],
  });

  final bool loading;
  final List<String> currencies;

  CurrencyCatalogState copyWith({bool? loading, List<String>? currencies}) =>
      CurrencyCatalogState(
        loading: loading ?? this.loading,
        currencies: currencies ?? this.currencies,
      );
}

class CurrencyCatalogBloc
    extends Bloc<CurrencyCatalogEvent, CurrencyCatalogState> {
  CurrencyCatalogBloc(this._repository) : super(const CurrencyCatalogState()) {
    on<CurrencyCatalogLoad>(_onLoad, transformer: restartable());
  }

  final ExchangeRateRepository _repository;

  Future<void> _onLoad(
    CurrencyCatalogLoad event,
    Emitter<CurrencyCatalogState> emit,
  ) async {
    emit(state.copyWith(loading: true));
    final result = await _repository.getCurrencies();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (catalog) {
        final codes = catalog.currencyCodes;
        emit(
          state.copyWith(
            loading: false,
            currencies: codes.isNotEmpty ? codes : state.currencies,
          ),
        );
      },
      failure: (_) => emit(state.copyWith(loading: false)),
    );
  }
}
