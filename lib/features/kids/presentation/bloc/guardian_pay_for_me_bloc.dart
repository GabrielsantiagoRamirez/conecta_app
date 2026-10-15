import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../exchange/data/exchange_rate_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../domain/repositories/kids_repository.dart';

sealed class GuardianPayForMeEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class GuardianPayForMeStarted extends GuardianPayForMeEvent {}

final class GuardianPayForMeApprove extends GuardianPayForMeEvent {
  GuardianPayForMeApprove(this.requestId);

  final int requestId;
}

final class GuardianPayForMeReject extends GuardianPayForMeEvent {
  GuardianPayForMeReject(this.requestId, {this.reason});

  final int requestId;
  final String? reason;
}

sealed class GuardianPayForMeEffect {}

final class GuardianPayForMeMessage extends GuardianPayForMeEffect {
  GuardianPayForMeMessage(this.message);

  final String message;
}

final class GuardianPayForMeSecretIssued extends GuardianPayForMeEffect {
  GuardianPayForMeSecretIssued(this.data);

  final Map<String, dynamic> data;
}

class PayForMeDebitPreview {
  const PayForMeDebitPreview({this.loading = false, this.line});

  final bool loading;
  final String? line;
}

enum GuardianPayForMeStatus { initial, loading, ready, failure }

class GuardianPayForMeState {
  const GuardianPayForMeState({
    this.status = GuardianPayForMeStatus.initial,
    this.items = const [],
    this.errorMessage,
    this.actingOnId,
    this.tutorCurrency = 'CLP',
    this.tutorCountry = 'CL',
    this.previews = const {},
    this.effect,
    this.effectId = 0,
  });

  final GuardianPayForMeStatus status;
  final List<dynamic> items;
  final String? errorMessage;
  final int? actingOnId;
  final String tutorCurrency;
  final String tutorCountry;
  final Map<int, PayForMeDebitPreview> previews;
  final GuardianPayForMeEffect? effect;
  final int effectId;

  GuardianPayForMeState copyWith({
    GuardianPayForMeStatus? status,
    List<dynamic>? items,
    String? errorMessage,
    bool clearError = false,
    int? actingOnId,
    bool clearActing = false,
    String? tutorCurrency,
    String? tutorCountry,
    Map<int, PayForMeDebitPreview>? previews,
    GuardianPayForMeEffect? effect,
    bool clearEffect = false,
    int? effectId,
  }) {
    return GuardianPayForMeState(
      status: status ?? this.status,
      items: items ?? this.items,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      actingOnId: clearActing ? null : actingOnId ?? this.actingOnId,
      tutorCurrency: tutorCurrency ?? this.tutorCurrency,
      tutorCountry: tutorCountry ?? this.tutorCountry,
      previews: previews ?? this.previews,
      effect: clearEffect ? null : effect ?? this.effect,
      effectId: effectId ?? this.effectId,
    );
  }
}

class GuardianPayForMeBloc
    extends Bloc<GuardianPayForMeEvent, GuardianPayForMeState> {
  GuardianPayForMeBloc(
    this._repository,
    this._profileRepository,
    this._exchangeRepository,
  ) : super(const GuardianPayForMeState()) {
    on<GuardianPayForMeStarted>(_onStarted, transformer: restartable());
    on<GuardianPayForMeApprove>(_onApprove, transformer: droppable());
    on<GuardianPayForMeReject>(_onReject, transformer: droppable());
  }

  final KidsRepository _repository;
  final ProfileRepository _profileRepository;
  final ExchangeRateRepository _exchangeRepository;

  Future<void> run(GuardianPayForMeEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onStarted(
    GuardianPayForMeStarted event,
    Emitter<GuardianPayForMeState> emit,
  ) async {
    try {
      await _load(emit);
    } finally {
      _finish(event);
    }
  }

  Future<void> _onApprove(
    GuardianPayForMeApprove event,
    Emitter<GuardianPayForMeState> emit,
  ) async {
    try {
      if (event.requestId <= 0) return;
      emit(state.copyWith(actingOnId: event.requestId));
      final result = await _repository.approvePayForMeRequest(event.requestId);
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          final pin = '${value['pin'] ?? ''}'.trim();
          final secretShown = value['secretShown'] == true;
          final effect = secretShown && pin.isNotEmpty
              ? GuardianPayForMeSecretIssued(value)
              : GuardianPayForMeMessage(
                  'Solicitud aprobada. La credencial ya había sido emitida o no requiere mostrarse.',
                );
          emit(
            state.copyWith(
              clearActing: true,
              effect: effect,
              effectId: state.effectId + 1,
            ),
          );
          if (isClosed || emit.isDone) return;
          await _load(emit);
        case Failure(:final error):
          emit(
            state.copyWith(
              clearActing: true,
              effect: GuardianPayForMeMessage(UserErrorMessage.from(error)),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _onReject(
    GuardianPayForMeReject event,
    Emitter<GuardianPayForMeState> emit,
  ) async {
    try {
      if (event.requestId <= 0) return;
      emit(state.copyWith(actingOnId: event.requestId));
      final result = await _repository.rejectPayForMeRequest(
        event.requestId,
        reason: event.reason,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          emit(
            state.copyWith(
              clearActing: true,
              effect: GuardianPayForMeMessage('Solicitud rechazada.'),
              effectId: state.effectId + 1,
            ),
          );
          if (isClosed || emit.isDone) return;
          await _load(emit);
        case Failure(:final error):
          emit(
            state.copyWith(
              clearActing: true,
              effect: GuardianPayForMeMessage(UserErrorMessage.from(error)),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _load(Emitter<GuardianPayForMeState> emit) async {
    final effectId = state.effectId;
    emit(
      state.copyWith(
        status: GuardianPayForMeStatus.loading,
        clearError: true,
        clearActing: true,
        clearEffect: true,
      ),
    );
    final profileFuture = _profileRepository.getMe();
    final requestsFuture = _repository.payForMeRequests();
    final profileResult = await profileFuture;
    if (isClosed || emit.isDone) return;
    final requestsResult = await requestsFuture;
    if (isClosed || emit.isDone) return;

    var tutorCountry = CountryRegistration.defaultCountryCode();
    var tutorCurrency = CountryRegistration.currencyForCountry(tutorCountry);
    profileResult.when(
      success: (profile) {
        final code = (profile.countryCode ?? '').trim().toUpperCase();
        tutorCountry = code.isNotEmpty
            ? code
            : CountryRegistration.defaultCountryCode();
        tutorCurrency = CountryRegistration.currencyForCountry(tutorCountry);
      },
      failure: (_) {},
    );

    switch (requestsResult) {
      case Failure(:final error):
        emit(
          GuardianPayForMeState(
            status: GuardianPayForMeStatus.failure,
            errorMessage: UserErrorMessage.from(error),
            tutorCountry: tutorCountry,
            tutorCurrency: tutorCurrency,
            effectId: effectId,
          ),
        );
      case Success(:final value):
        final seeded = _seedPreviews(
          value,
          tutorCountry: tutorCountry,
          tutorCurrency: tutorCurrency,
        );
        emit(
          GuardianPayForMeState(
            status: GuardianPayForMeStatus.ready,
            items: value,
            tutorCountry: tutorCountry,
            tutorCurrency: tutorCurrency,
            previews: seeded.previews,
            effectId: effectId,
          ),
        );
        if (seeded.pending.isEmpty) return;
        final pending = seeded.pending.entries.toList();
        final resolved = await Future.wait(pending.map((entry) => entry.value));
        if (isClosed || emit.isDone) return;
        final previews = Map<int, PayForMeDebitPreview>.from(seeded.previews);
        for (var index = 0; index < pending.length; index++) {
          previews[pending[index].key] = PayForMeDebitPreview(
            line: resolved[index],
          );
        }
        emit(
          state.copyWith(
            status: GuardianPayForMeStatus.ready,
            previews: previews,
            tutorCountry: tutorCountry,
            tutorCurrency: tutorCurrency,
            items: value,
            clearError: true,
            clearActing: true,
            clearEffect: true,
          ),
        );
    }
  }

  _SeededPreviews _seedPreviews(
    List<dynamic> items, {
    required String tutorCountry,
    required String tutorCurrency,
  }) {
    final previews = <int, PayForMeDebitPreview>{};
    final pending = <int, Future<String>>{};
    for (var index = 0; index < items.length; index++) {
      final raw = items[index];
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final amount = _num(item['amount']);
      final from = _requestCurrency(item);
      final to = tutorCurrency.trim().toUpperCase();
      if (amount <= 0) continue;
      if (from == to) {
        previews[index] = PayForMeDebitPreview(
          line:
              'Se debitará $to ${amount.toStringAsFixed(0)} de tu cuenta '
              '(${CountryRegistration.countryLabel(tutorCountry)}).',
        );
        continue;
      }
      previews[index] = const PayForMeDebitPreview(loading: true);
      pending[index] = _convertLine(
        amount: amount,
        from: from,
        to: to,
        tutorCountry: tutorCountry,
      );
    }
    return _SeededPreviews(previews, pending);
  }

  Future<String> _convertLine({
    required double amount,
    required String from,
    required String to,
    required String tutorCountry,
  }) async {
    final result = await _exchangeRepository.convert(
      amount: amount,
      from: from,
      to: to,
    );
    return result.when(
      success: (conversion) =>
          '≈ $to ${conversion.convertedAmount.toStringAsFixed(0)} '
          'en tu cuenta (${CountryRegistration.countryLabel(tutorCountry)}). '
          'Tasa aprox. ${conversion.exchangeRate.toStringAsFixed(4)}.',
      failure: (_) =>
          'El menor pide en $from. Tu cuenta es $to; '
          'al aprobar el servidor debe convertir a tu moneda.',
    );
  }

  void _finish(GuardianPayForMeEvent event) {
    if (!event.completer.isCompleted) event.completer.complete(null);
  }
}

class _SeededPreviews {
  const _SeededPreviews(this.previews, this.pending);

  final Map<int, PayForMeDebitPreview> previews;
  final Map<int, Future<String>> pending;
}

String _requestCurrency(Map item) {
  final raw = '${item['currency'] ?? item['Currency'] ?? ''}'
      .trim()
      .toUpperCase();
  if (raw.isNotEmpty) return raw;
  final country = '${item['country'] ?? item['countryCode'] ?? ''}'
      .trim()
      .toUpperCase();
  if (country.isNotEmpty) return CountryRegistration.currencyForCountry(country);
  return 'COP';
}

double _num(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
