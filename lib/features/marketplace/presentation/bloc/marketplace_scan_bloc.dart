import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../domain/entities/marketplace_models.dart';
import '../../domain/repositories/marketplace_repository.dart';

sealed class MarketplaceScanEvent {
  const MarketplaceScanEvent();
}

final class MarketplaceScanSubmit extends MarketplaceScanEvent {
  const MarketplaceScanSubmit(this.qrCode);

  final String qrCode;
}

final class MarketplaceScanClear extends MarketplaceScanEvent {
  const MarketplaceScanClear();
}

class MarketplaceScanState {
  const MarketplaceScanState({
    this.busy = false,
    this.store,
    this.errorMessage,
    this.resultSeq = 0,
  });

  final bool busy;
  final MarketplaceStore? store;
  final String? errorMessage;
  final int resultSeq;

  MarketplaceScanState copyWith({
    bool? busy,
    MarketplaceStore? store,
    String? errorMessage,
    int? resultSeq,
    bool clearStore = false,
    bool clearError = false,
  }) => MarketplaceScanState(
    busy: busy ?? this.busy,
    store: clearStore ? null : store ?? this.store,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    resultSeq: resultSeq ?? this.resultSeq,
  );
}

class MarketplaceScanBloc
    extends Bloc<MarketplaceScanEvent, MarketplaceScanState> {
  MarketplaceScanBloc(this._repository, this._location)
    : super(const MarketplaceScanState()) {
    on<MarketplaceScanSubmit>(_onSubmit, transformer: droppable());
    on<MarketplaceScanClear>(
      (_, emit) => emit(state.copyWith(clearStore: true, clearError: true)),
    );
  }

  final MarketplaceRepository _repository;
  final LocationService _location;

  Future<void> _onSubmit(
    MarketplaceScanSubmit event,
    Emitter<MarketplaceScanState> emit,
  ) async {
    final code = event.qrCode.trim();
    if (code.isEmpty || state.busy) return;
    emit(state.copyWith(busy: true, clearError: true, clearStore: true));
    double? lat;
    double? lng;
    try {
      final location = await _location.currentLocation();
      lat = location.latitude;
      lng = location.longitude;
    } catch (_) {}
    if (isClosed || emit.isDone) return;
    final result = await _repository.scanQr(
      qrCode: code,
      latitude: lat,
      longitude: lng,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (store) => emit(
        state.copyWith(busy: false, store: store, resultSeq: state.resultSeq + 1),
      ),
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          errorMessage: UserErrorMessage.from(error),
          resultSeq: state.resultSeq + 1,
        ),
      ),
    );
  }
}
