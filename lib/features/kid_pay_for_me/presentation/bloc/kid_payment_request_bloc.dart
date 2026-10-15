import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';

sealed class KidPaymentRequestEvent {
  const KidPaymentRequestEvent();
}

final class KidPaymentRequestStarted extends KidPaymentRequestEvent {
  const KidPaymentRequestStarted(this.requestId);

  final int requestId;
}

final class KidPaymentRequestRefresh extends KidPaymentRequestEvent {
  const KidPaymentRequestRefresh();
}

final class KidPaymentRequestCancel extends KidPaymentRequestEvent {
  const KidPaymentRequestCancel();
}

enum KidPaymentRequestStatus { initial, loading, loaded, cancelled, failure }

class KidPaymentRequestState {
  const KidPaymentRequestState({
    this.status = KidPaymentRequestStatus.initial,
    this.request,
    this.errorMessage,
    this.cancelling = false,
    this.requestId = 0,
  });

  final KidPaymentRequestStatus status;
  final PaymentRequest? request;
  final String? errorMessage;
  final bool cancelling;
  final int requestId;

  KidPaymentRequestState copyWith({
    KidPaymentRequestStatus? status,
    PaymentRequest? request,
    String? errorMessage,
    bool? cancelling,
    int? requestId,
    bool clearError = false,
  }) {
    return KidPaymentRequestState(
      status: status ?? this.status,
      request: request ?? this.request,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      cancelling: cancelling ?? this.cancelling,
      requestId: requestId ?? this.requestId,
    );
  }
}

class KidPaymentRequestBloc
    extends Bloc<KidPaymentRequestEvent, KidPaymentRequestState> {
  KidPaymentRequestBloc(this._repository)
    : super(const KidPaymentRequestState()) {
    on<KidPaymentRequestStarted>(_onStarted);
    on<KidPaymentRequestRefresh>(_onRefresh);
    on<KidPaymentRequestCancel>(_onCancel, transformer: droppable());
  }

  final KidsRepository _repository;
  Timer? _poll;

  @override
  Future<void> close() {
    _poll?.cancel();
    return super.close();
  }

  Future<void> _onStarted(
    KidPaymentRequestStarted event,
    Emitter<KidPaymentRequestState> emit,
  ) async {
    emit(state.copyWith(requestId: event.requestId, status: KidPaymentRequestStatus.loading));
    await _refresh(emit);
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!isClosed) add(const KidPaymentRequestRefresh());
    });
  }

  Future<void> _onRefresh(
    KidPaymentRequestRefresh event,
    Emitter<KidPaymentRequestState> emit,
  ) => _refresh(emit);

  Future<void> _refresh(Emitter<KidPaymentRequestState> emit) async {
    if (state.requestId == 0) return;
    final result = await _repository.paymentRequest(state.requestId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) {
        if (!value.isPendingParent) _poll?.cancel();
        emit(
          state.copyWith(
            status: KidPaymentRequestStatus.loaded,
            request: value,
            clearError: true,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: KidPaymentRequestStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onCancel(
    KidPaymentRequestCancel event,
    Emitter<KidPaymentRequestState> emit,
  ) async {
    emit(state.copyWith(cancelling: true));
    final result = await _repository.cancelPaymentRequest(state.requestId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) {
        _poll?.cancel();
        emit(
          state.copyWith(
            status: KidPaymentRequestStatus.cancelled,
            cancelling: false,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          cancelling: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }
}
