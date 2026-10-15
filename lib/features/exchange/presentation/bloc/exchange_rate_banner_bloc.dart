import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/exchange_rate_repository.dart';

sealed class ExchangeRateBannerEvent {
  const ExchangeRateBannerEvent();
}

final class ExchangeRateBannerStarted extends ExchangeRateBannerEvent {
  const ExchangeRateBannerStarted();
}

class ExchangeRateBannerState {
  const ExchangeRateBannerState({this.loading = true, this.summary});

  final bool loading;
  final String? summary;

  ExchangeRateBannerState copyWith({bool? loading, String? summary}) {
    return ExchangeRateBannerState(
      loading: loading ?? this.loading,
      summary: summary ?? this.summary,
    );
  }
}

class ExchangeRateBannerBloc
    extends Bloc<ExchangeRateBannerEvent, ExchangeRateBannerState> {
  ExchangeRateBannerBloc(this._repository)
    : super(const ExchangeRateBannerState()) {
    on<ExchangeRateBannerStarted>(_onStarted);
  }

  final ExchangeRateRepository _repository;

  Future<void> _onStarted(
    ExchangeRateBannerStarted event,
    Emitter<ExchangeRateBannerState> emit,
  ) async {
    final copToClp = await _repository.convert(
      amount: 100000,
      from: 'COP',
      to: 'CLP',
    );
    if (isClosed || emit.isDone) return;
    final copToUsd = await _repository.convert(
      amount: 100000,
      from: 'COP',
      to: 'USD',
    );
    if (isClosed || emit.isDone) return;
    final parts = <String>[];
    copToClp.when(
      success: (c) => parts.add(
        '100.000 COP ≈ ${c.convertedAmount.toStringAsFixed(0)} CLP',
      ),
      failure: (_) {},
    );
    copToUsd.when(
      success: (c) =>
          parts.add('≈ ${c.convertedAmount.toStringAsFixed(2)} USD'),
      failure: (_) {},
    );
    emit(
      ExchangeRateBannerState(
        loading: false,
        summary: parts.isEmpty ? null : parts.join(' · '),
      ),
    );
  }
}
