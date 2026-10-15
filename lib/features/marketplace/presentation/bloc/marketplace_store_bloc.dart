import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/entities/marketplace_models.dart';
import '../../domain/repositories/marketplace_repository.dart';

sealed class MarketplaceStoreEvent {
  const MarketplaceStoreEvent();
}

final class MarketplaceStoreLoad extends MarketplaceStoreEvent {
  const MarketplaceStoreLoad(this.storeId);

  final int storeId;
}

enum MarketplaceStoreStatus { initial, loading, loaded, failure }

class MarketplaceStoreState {
  const MarketplaceStoreState({
    this.status = MarketplaceStoreStatus.initial,
    this.store,
    this.errorMessage,
  });

  final MarketplaceStoreStatus status;
  final MarketplaceStore? store;
  final String? errorMessage;

  MarketplaceStoreState copyWith({
    MarketplaceStoreStatus? status,
    MarketplaceStore? store,
    String? errorMessage,
    bool clearError = false,
  }) => MarketplaceStoreState(
    status: status ?? this.status,
    store: store ?? this.store,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );
}

class MarketplaceStoreBloc
    extends Bloc<MarketplaceStoreEvent, MarketplaceStoreState> {
  MarketplaceStoreBloc(this._repository) : super(const MarketplaceStoreState()) {
    on<MarketplaceStoreLoad>(_onLoad);
  }

  final MarketplaceRepository _repository;

  Future<void> _onLoad(
    MarketplaceStoreLoad event,
    Emitter<MarketplaceStoreState> emit,
  ) async {
    emit(
      state.copyWith(status: MarketplaceStoreStatus.loading, clearError: true),
    );
    final result = await _repository.storeProfile(event.storeId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (store) => emit(
        state.copyWith(status: MarketplaceStoreStatus.loaded, store: store),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: MarketplaceStoreStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }
}
