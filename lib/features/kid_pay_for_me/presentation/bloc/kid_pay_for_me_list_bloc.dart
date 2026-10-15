import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';

sealed class KidPayForMeListEvent {
  const KidPayForMeListEvent();
}

final class KidPayForMeListStarted extends KidPayForMeListEvent {
  const KidPayForMeListStarted();
}

final class KidPayForMeListCancel extends KidPayForMeListEvent {
  const KidPayForMeListCancel(this.id);

  final int id;
}

enum KidPayForMeListStatus { initial, loading, loaded, failure }

class KidPayForMeListState {
  const KidPayForMeListState({
    this.status = KidPayForMeListStatus.initial,
    this.items = const [],
    this.errorMessage,
  });

  final KidPayForMeListStatus status;
  final List<PaymentRequest> items;
  final String? errorMessage;

  KidPayForMeListState copyWith({
    KidPayForMeListStatus? status,
    List<PaymentRequest>? items,
    String? errorMessage,
    bool clearError = false,
  }) {
    return KidPayForMeListState(
      status: status ?? this.status,
      items: items ?? this.items,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class KidPayForMeListBloc
    extends Bloc<KidPayForMeListEvent, KidPayForMeListState> {
  KidPayForMeListBloc(this._repository) : super(const KidPayForMeListState()) {
    on<KidPayForMeListStarted>(_onLoad);
    on<KidPayForMeListCancel>(_onCancel, transformer: droppable());
  }

  final KidsRepository _repository;

  Future<void> _onLoad(
    KidPayForMeListStarted event,
    Emitter<KidPayForMeListState> emit,
  ) async {
    emit(
      state.copyWith(status: KidPayForMeListStatus.loading, clearError: true),
    );
    final result = await _repository.sentPaymentRequests();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(status: KidPayForMeListStatus.loaded, items: items),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: KidPayForMeListStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onCancel(
    KidPayForMeListCancel event,
    Emitter<KidPayForMeListState> emit,
  ) async {
    final result = await _repository.cancelPaymentRequest(event.id);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => add(const KidPayForMeListStarted()),
      failure: (error) => emit(
        state.copyWith(errorMessage: UserErrorMessage.from(error)),
      ),
    );
  }
}
