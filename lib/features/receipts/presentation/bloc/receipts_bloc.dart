import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../domain/repositories/receipts_repository.dart';
import 'receipts_event.dart';
import 'receipts_state.dart';

export 'receipts_event.dart';

class ReceiptsBloc extends Bloc<ReceiptsEvent, ReceiptsState> {
  ReceiptsBloc(this._repository) : super(const ReceiptsState()) {
    on<ReceiptsLoad>(_onLoad, transformer: restartable());
    on<ReceiptsLoadDetail>(_onLoadDetail, transformer: restartable());
  }

  final ReceiptsRepository _repository;

  Future<void> _onLoad(ReceiptsLoad event, Emitter<ReceiptsState> emit) async {
    emit(const ReceiptsState(status: ReceiptsStatus.loading));
    final result = await _repository.receipts();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        ReceiptsState(
          status: items.isEmpty ? ReceiptsStatus.empty : ReceiptsStatus.loaded,
          receipts: items,
        ),
      ),
      failure: (error) => emit(
        ReceiptsState(
          status: ReceiptsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onLoadDetail(
    ReceiptsLoadDetail event,
    Emitter<ReceiptsState> emit,
  ) async {
    emit(
      ReceiptsState(status: ReceiptsStatus.loading, receipts: state.receipts),
    );
    final result = await _repository.receipt(event.id);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (item) => emit(
        ReceiptsState(
          status: ReceiptsStatus.loaded,
          receipts: state.receipts,
          selected: item,
        ),
      ),
      failure: (error) => emit(
        ReceiptsState(
          status: ReceiptsStatus.failure,
          receipts: state.receipts,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }
}
