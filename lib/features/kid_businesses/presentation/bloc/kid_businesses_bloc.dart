import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';

sealed class KidBusinessesEvent {
  const KidBusinessesEvent();
}

final class KidBusinessesStarted extends KidBusinessesEvent {
  const KidBusinessesStarted({this.query = ''});

  final String query;
}

final class KidBusinessesReadQr extends KidBusinessesEvent {
  const KidBusinessesReadQr(this.value);

  final String value;
}

final class KidBusinessesValidateId extends KidBusinessesEvent {
  const KidBusinessesValidateId(this.value);

  final String value;
}

final class KidBusinessesOpen extends KidBusinessesEvent {
  const KidBusinessesOpen(this.commerceId);

  final int commerceId;
}

final class KidBusinessesClearResolved extends KidBusinessesEvent {
  const KidBusinessesClearResolved();
}

enum KidBusinessesStatus { initial, loading, loaded, failure }

class KidBusinessesState {
  const KidBusinessesState({
    this.status = KidBusinessesStatus.initial,
    this.items = const [],
    this.errorMessage,
    this.resolved,
    this.resolveSeq = 0,
  });

  final KidBusinessesStatus status;
  final List<KidsCommerceItem> items;
  final String? errorMessage;
  final KidsCommerceItem? resolved;
  final int resolveSeq;

  KidBusinessesState copyWith({
    KidBusinessesStatus? status,
    List<KidsCommerceItem>? items,
    String? errorMessage,
    KidsCommerceItem? resolved,
    int? resolveSeq,
    bool clearError = false,
    bool clearResolved = false,
  }) {
    return KidBusinessesState(
      status: status ?? this.status,
      items: items ?? this.items,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      resolved: clearResolved ? null : resolved ?? this.resolved,
      resolveSeq: resolveSeq ?? this.resolveSeq,
    );
  }
}

class KidBusinessesBloc extends Bloc<KidBusinessesEvent, KidBusinessesState> {
  KidBusinessesBloc(this._repository) : super(const KidBusinessesState()) {
    on<KidBusinessesStarted>(_onSearch, transformer: restartable());
    on<KidBusinessesReadQr>(_onQr, transformer: droppable());
    on<KidBusinessesValidateId>(_onValidate, transformer: droppable());
    on<KidBusinessesOpen>(_onOpen, transformer: droppable());
    on<KidBusinessesClearResolved>(
      (event, emit) => emit(state.copyWith(clearResolved: true)),
    );
  }

  final KidsRepository _repository;

  Future<void> _onSearch(
    KidBusinessesStarted event,
    Emitter<KidBusinessesState> emit,
  ) async {
    emit(state.copyWith(status: KidBusinessesStatus.loading, clearError: true));
    final result = await _repository.searchCommerce(name: event.query.trim());
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(status: KidBusinessesStatus.loaded, items: items),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: KidBusinessesStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onQr(
    KidBusinessesReadQr event,
    Emitter<KidBusinessesState> emit,
  ) async {
    final result = await _repository.readCommerceQr(
      CommerceQrReadRequest(event.value),
    );
    if (isClosed || emit.isDone) return;
    _resolve(result, emit);
  }

  Future<void> _onValidate(
    KidBusinessesValidateId event,
    Emitter<KidBusinessesState> emit,
  ) async {
    final id = int.tryParse(event.value);
    if (id == null || id <= 0) {
      emit(
        state.copyWith(
          errorMessage: UserErrorMessage.from(
            const FormatException('invalid-commerce-id'),
          ),
        ),
      );
      return;
    }
    final result = await _repository.validateCommerceId(
      CommerceIdValidateRequest(id),
    );
    if (isClosed || emit.isDone) return;
    _resolve(result, emit);
  }

  Future<void> _onOpen(
    KidBusinessesOpen event,
    Emitter<KidBusinessesState> emit,
  ) async {
    final result = await _repository.commerce(event.commerceId);
    if (isClosed || emit.isDone) return;
    _resolve(result, emit);
  }

  void _resolve(
    dynamic result,
    Emitter<KidBusinessesState> emit,
  ) {
    result.when(
      success: (KidsCommerceItem item) => emit(
        state.copyWith(resolved: item, resolveSeq: state.resolveSeq + 1),
      ),
      failure: (Object error) =>
          emit(state.copyWith(errorMessage: UserErrorMessage.from(error))),
    );
  }
}
