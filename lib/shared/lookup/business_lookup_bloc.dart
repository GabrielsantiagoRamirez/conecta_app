import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/errors/user_error_message.dart';
import '../../features/kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../features/kids_v2/domain/models/kids_v2_models.dart';

sealed class BusinessLookupEvent {
  const BusinessLookupEvent();
}

final class BusinessLookupSearch extends BusinessLookupEvent {
  const BusinessLookupSearch(this.name);
  final String name;
}

final class BusinessLookupReadQr extends BusinessLookupEvent {
  const BusinessLookupReadQr(this.raw);
  final String raw;
}

class BusinessLookupState {
  const BusinessLookupState({
    this.searching = false,
    this.results = const [],
    this.error,
    this.scanned,
    this.scanSeq = 0,
  });

  final bool searching;
  final List<KidsCommerceItem> results;
  final String? error;
  final KidsCommerceItem? scanned;
  final int scanSeq;

  BusinessLookupState copyWith({
    bool? searching,
    List<KidsCommerceItem>? results,
    String? error,
    KidsCommerceItem? scanned,
    int? scanSeq,
    bool clearError = false,
    bool clearScanned = false,
  }) => BusinessLookupState(
    searching: searching ?? this.searching,
    results: results ?? this.results,
    error: clearError ? null : error ?? this.error,
    scanned: clearScanned ? null : scanned ?? this.scanned,
    scanSeq: scanSeq ?? this.scanSeq,
  );
}

class BusinessLookupBloc
    extends Bloc<BusinessLookupEvent, BusinessLookupState> {
  BusinessLookupBloc(this._repository) : super(const BusinessLookupState()) {
    on<BusinessLookupSearch>(_onSearch, transformer: restartable());
    on<BusinessLookupReadQr>(_onReadQr, transformer: droppable());
  }

  final KidsRepository _repository;

  Future<void> _onSearch(
    BusinessLookupSearch event,
    Emitter<BusinessLookupState> emit,
  ) async {
    final name = event.name.trim();
    if (name.isEmpty) {
      emit(
        state.copyWith(
          searching: false,
          error: 'Escribe el nombre del comercio.',
        ),
      );
      return;
    }
    emit(state.copyWith(searching: true, clearError: true, results: const []));
    final result = await _repository.searchCommerce(name: name);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          searching: false,
          results: items,
          error: items.isEmpty
              ? 'No encontramos comercios con ese nombre.'
              : null,
          clearError: items.isNotEmpty,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(searching: false, error: UserErrorMessage.from(error)),
      ),
    );
  }

  Future<void> _onReadQr(
    BusinessLookupReadQr event,
    Emitter<BusinessLookupState> emit,
  ) async {
    emit(state.copyWith(searching: true, clearError: true));
    final result = await _repository.readCommerceQr(
      CommerceQrReadRequest(event.raw),
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (item) => emit(
        state.copyWith(
          searching: false,
          scanned: item,
          scanSeq: state.scanSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(searching: false, error: UserErrorMessage.from(error)),
      ),
    );
  }
}
