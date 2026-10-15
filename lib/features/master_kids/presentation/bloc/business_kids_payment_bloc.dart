import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';

sealed class BusinessKidsPaymentEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class BusinessKidsPaymentStarted extends BusinessKidsPaymentEvent {}

final class BusinessKidsPaymentBusy extends BusinessKidsPaymentEvent {}

final class BusinessKidsPaymentReport extends BusinessKidsPaymentEvent {
  BusinessKidsPaymentReport(this.message);

  final String message;
}

final class BusinessKidsPaymentValidate extends BusinessKidsPaymentEvent {
  BusinessKidsPaymentValidate({required this.token, required this.pin});

  final String token;
  final String pin;
}

final class BusinessKidsPaymentExecute extends BusinessKidsPaymentEvent {
  BusinessKidsPaymentExecute({
    required this.token,
    required this.pin,
    required this.latitude,
    required this.longitude,
  });

  final String token;
  final String pin;
  final double latitude;
  final double longitude;
}

class BusinessKidsPaymentState {
  const BusinessKidsPaymentState({
    this.loading = false,
    this.validation,
    this.message,
    this.executeKey = '',
    this.clearFieldsId = 0,
  });

  final bool loading;
  final PaymentTokenValidation? validation;
  final String? message;
  final String executeKey;
  final int clearFieldsId;

  BusinessKidsPaymentState copyWith({
    bool? loading,
    PaymentTokenValidation? validation,
    bool clearValidation = false,
    String? message,
    bool clearMessage = false,
    String? executeKey,
    int? clearFieldsId,
  }) {
    return BusinessKidsPaymentState(
      loading: loading ?? this.loading,
      validation: clearValidation ? null : validation ?? this.validation,
      message: clearMessage ? null : message ?? this.message,
      executeKey: executeKey ?? this.executeKey,
      clearFieldsId: clearFieldsId ?? this.clearFieldsId,
    );
  }
}

class BusinessKidsPaymentBloc
    extends Bloc<BusinessKidsPaymentEvent, BusinessKidsPaymentState> {
  BusinessKidsPaymentBloc(this._repository)
    : super(
        BusinessKidsPaymentState(
          executeKey: IdempotencyKey.generate('kids-execute'),
        ),
      ) {
    on<BusinessKidsPaymentStarted>(_onStarted);
    on<BusinessKidsPaymentBusy>(_onBusy);
    on<BusinessKidsPaymentReport>(_onReport);
    on<BusinessKidsPaymentValidate>(_onValidate, transformer: droppable());
    on<BusinessKidsPaymentExecute>(_onExecute, transformer: droppable());
  }

  final MasterKidsRepository _repository;

  Future<void> _onStarted(
    BusinessKidsPaymentStarted event,
    Emitter<BusinessKidsPaymentState> emit,
  ) async {
    _finish(event);
  }

  Future<void> _onBusy(
    BusinessKidsPaymentBusy event,
    Emitter<BusinessKidsPaymentState> emit,
  ) async {
    emit(state.copyWith(loading: true, clearMessage: true));
    _finish(event);
  }

  Future<void> _onReport(
    BusinessKidsPaymentReport event,
    Emitter<BusinessKidsPaymentState> emit,
  ) async {
    emit(state.copyWith(loading: false, message: event.message));
    _finish(event);
  }

  Future<void> _onValidate(
    BusinessKidsPaymentValidate event,
    Emitter<BusinessKidsPaymentState> emit,
  ) async {
    try {
      emit(state.copyWith(loading: true, clearMessage: true));
      final result = await _repository.validatePaymentToken(
        PaymentTokenValidateCommand(token: event.token, pin: event.pin),
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            state.copyWith(
              loading: false,
              validation: value,
              message: value.valid
                  ? 'Credencial válida para ${value.currency} ${value.amount?.toStringAsFixed(0)}.'
                  : value.reason ?? 'La credencial no es válida.',
            ),
          );
        case Failure(:final error):
          emit(
            state.copyWith(
              loading: false,
              message: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _onExecute(
    BusinessKidsPaymentExecute event,
    Emitter<BusinessKidsPaymentState> emit,
  ) async {
    try {
      final executeKey = state.executeKey;
      emit(state.copyWith(loading: true, clearMessage: true));
      final result = await _repository.executePayment(
        PaymentExecuteCommand(
          token: event.token,
          pin: event.pin,
          idempotencyKey: executeKey,
          latitude: event.latitude,
          longitude: event.longitude,
        ),
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            state.copyWith(
              loading: false,
              clearValidation: true,
              message:
                  'Pago ejecutado: ${value.currency} ${value.amount.toStringAsFixed(0)}.',
              executeKey: IdempotencyKey.generate('kids-execute'),
              clearFieldsId: state.clearFieldsId + 1,
            ),
          );
        case Failure(:final error):
          emit(
            state.copyWith(
              loading: false,
              message: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  void _finish(BusinessKidsPaymentEvent event) {
    if (!event.completer.isCompleted) event.completer.complete(null);
  }
}
