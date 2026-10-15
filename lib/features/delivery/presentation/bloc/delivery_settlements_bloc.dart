import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/repositories/delivery_repository.dart';
import 'delivery_settlements_event.dart';
import 'delivery_settlements_state.dart';

export 'delivery_settlements_event.dart';
export 'delivery_settlements_state.dart';

class DeliverySettlementsBloc
    extends Bloc<DeliverySettlementsEvent, DeliverySettlementsState> {
  DeliverySettlementsBloc(this._repository)
    : super(const DeliverySettlementsState()) {
    on<DeliverySettlementsStarted>(_onStarted, transformer: restartable());
  }

  final DeliveryRepository _repository;

  Future<void> _onStarted(
    DeliverySettlementsStarted event,
    Emitter<DeliverySettlementsState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          status: DeliverySettlementsStatus.loading,
          clearError: true,
        ),
      );
      final result = await _repository.settlements();
      if (isClosed || emit.isDone) return;
      result.when(
        success: (items) => emit(
          state.copyWith(
            status: DeliverySettlementsStatus.loaded,
            items: items,
            clearError: true,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: DeliverySettlementsStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      if (event.completer != null && !event.completer!.isCompleted) {
        event.completer!.complete();
      }
    }
  }
}
