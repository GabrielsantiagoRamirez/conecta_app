import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../data/vakupli_repository.dart';
import '../../domain/entities/vakupli_plan.dart';

sealed class VakuExtraSlotsAckEvent {
  const VakuExtraSlotsAckEvent();
}

final class VakuExtraSlotsAckLoad extends VakuExtraSlotsAckEvent {
  const VakuExtraSlotsAckLoad();
}

class VakuExtraSlotsAckState {
  const VakuExtraSlotsAckState({
    this.ready = false,
    this.failed = false,
    this.status,
  });

  final bool ready;
  final bool failed;
  final VakupliExtraSlotsMe? status;

  VakuExtraSlotsAckState copyWith({
    bool? ready,
    bool? failed,
    VakupliExtraSlotsMe? status,
  }) => VakuExtraSlotsAckState(
    ready: ready ?? this.ready,
    failed: failed ?? this.failed,
    status: status ?? this.status,
  );
}

/// Reads extra-slot status before a membership upgrade. Separate from
/// [VakupliBloc] so the pay flow stays untouched.
class VakuExtraSlotsAckBloc
    extends Bloc<VakuExtraSlotsAckEvent, VakuExtraSlotsAckState> {
  VakuExtraSlotsAckBloc(this._repository)
    : super(const VakuExtraSlotsAckState()) {
    on<VakuExtraSlotsAckLoad>(_onLoad, transformer: droppable());
  }

  final VakupliRepository _repository;

  static VakuExtraSlotsAckBloc create() =>
      VakuExtraSlotsAckBloc(getIt<VakupliRepository>());

  Future<void> _onLoad(
    VakuExtraSlotsAckLoad event,
    Emitter<VakuExtraSlotsAckState> emit,
  ) async {
    final result = await _repository.myExtraSlots();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (status) =>
          emit(state.copyWith(ready: true, failed: false, status: status)),
      failure: (_) => emit(state.copyWith(ready: true, failed: true)),
    );
  }
}
