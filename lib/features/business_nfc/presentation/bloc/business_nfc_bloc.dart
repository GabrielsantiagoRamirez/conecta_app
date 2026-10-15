import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/business_nfc_repository.dart';
import '../../domain/business_nfc_models.dart';
import 'business_nfc_event.dart';
import 'business_nfc_state.dart';

export 'business_nfc_event.dart';
export 'business_nfc_state.dart';

class BusinessNfcBloc extends Bloc<BusinessNfcEvent, BusinessNfcState> {
  BusinessNfcBloc(this._repository) : super(const BusinessNfcState()) {
    on<BusinessNfcValidateRequested>(_onValidate);
    on<BusinessNfcChargeRequested>(_onCharge, transformer: droppable());
    on<BusinessNfcCleared>(_onCleared);
  }

  final BusinessNfcRepository _repository;

  Future<void> run(BusinessNfcEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onValidate(
    BusinessNfcValidateRequested event,
    Emitter<BusinessNfcState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearMessage: true));
    final result = await _repository.validate(
      BusinessNfcValidateCommand(
        sessionId: event.credential.sessionId,
        token: event.credential.token,
      ),
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (value) => emit(
        state.copyWith(
          busy: false,
          credential: event.credential,
          validation: value,
          message: value.valid
              ? 'Credencial válida.'
              : value.reason ?? 'Credencial rechazada.',
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          message: UserErrorMessage.from(error),
          effect: BusinessNfcEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, null);
  }

  Future<void> _onCharge(
    BusinessNfcChargeRequested event,
    Emitter<BusinessNfcState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearMessage: true));
    final result = await _repository.charge(
      BusinessNfcChargeCommand(
        sessionId: event.credential.sessionId,
        token: event.credential.token,
        idempotencyKey: event.idempotencyKey,
      ),
    );
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return;
    }
    result.when(
      success: (charge) => emit(
        state.copyWith(
          busy: false,
          charge: charge,
          clearCredential: true,
          clearValidation: true,
          message:
              'Cobro ${charge.status}: ${charge.currency ?? ''} '
              '${charge.amount?.toStringAsFixed(2) ?? ''}.',
          effect: BusinessNfcEffect.charged,
          effectSerial: state.effectSerial + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          message: UserErrorMessage.from(error),
          effect: BusinessNfcEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, null);
  }

  void _onCleared(BusinessNfcCleared event, Emitter<BusinessNfcState> emit) {
    emit(state.copyWith(clearCredential: true, clearValidation: true));
    _finish(event, null);
  }

  void _finish(BusinessNfcEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}
