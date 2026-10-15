import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';

sealed class MasterPaymentRequestsEvent {
  const MasterPaymentRequestsEvent();
}

final class MasterPaymentRequestsStarted extends MasterPaymentRequestsEvent {
  const MasterPaymentRequestsStarted();
}

final class MasterPaymentRequestsErrorDismissed
    extends MasterPaymentRequestsEvent {
  const MasterPaymentRequestsErrorDismissed();
}

final class MasterPaymentRequestsApproveRequested
    extends MasterPaymentRequestsEvent {
  const MasterPaymentRequestsApproveRequested(this.request);

  final PaymentRequest request;
}

final class MasterPaymentRequestsPolicyAccepted
    extends MasterPaymentRequestsEvent {
  const MasterPaymentRequestsPolicyAccepted();
}

final class MasterPaymentRequestsPolicyDeclined
    extends MasterPaymentRequestsEvent {
  const MasterPaymentRequestsPolicyDeclined();
}

final class MasterPaymentRequestsRejectRequested
    extends MasterPaymentRequestsEvent {
  const MasterPaymentRequestsRejectRequested({
    required this.id,
    required this.reason,
  });

  final int id;
  final String reason;
}

class MasterPaymentRequestsState {
  const MasterPaymentRequestsState({
    this.items = const [],
    this.loading = true,
    this.actingId,
    this.error,
    this.pendingPolicy,
    this.pendingRequest,
    this.policyNonce = 0,
    this.issued,
    this.issuedNonce = 0,
  });

  final List<PaymentRequest> items;
  final bool loading;
  final int? actingId;
  final String? error;
  final ReservationPolicy? pendingPolicy;
  final PaymentRequest? pendingRequest;
  final int policyNonce;
  final PaymentTokenIssued? issued;
  final int issuedNonce;

  MasterPaymentRequestsState copyWith({
    List<PaymentRequest>? items,
    bool? loading,
    int? actingId,
    bool clearActing = false,
    String? error,
    bool clearError = false,
    ReservationPolicy? pendingPolicy,
    PaymentRequest? pendingRequest,
    bool clearPending = false,
    int? policyNonce,
    PaymentTokenIssued? issued,
    int? issuedNonce,
  }) {
    return MasterPaymentRequestsState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      actingId: clearActing ? null : (actingId ?? this.actingId),
      error: clearError ? null : (error ?? this.error),
      pendingPolicy: clearPending
          ? null
          : (pendingPolicy ?? this.pendingPolicy),
      pendingRequest: clearPending
          ? null
          : (pendingRequest ?? this.pendingRequest),
      policyNonce: policyNonce ?? this.policyNonce,
      issued: issued ?? this.issued,
      issuedNonce: issuedNonce ?? this.issuedNonce,
    );
  }
}

class MasterPaymentRequestsBloc
    extends Bloc<MasterPaymentRequestsEvent, MasterPaymentRequestsState> {
  MasterPaymentRequestsBloc(this._master, this._kids)
    : super(const MasterPaymentRequestsState()) {
    on<MasterPaymentRequestsStarted>(_onStarted, transformer: restartable());
    on<MasterPaymentRequestsErrorDismissed>(_onDismissed);
    on<MasterPaymentRequestsApproveRequested>(
      _onApprove,
      transformer: droppable(),
    );
    on<MasterPaymentRequestsPolicyAccepted>(
      _onPolicyAccepted,
      transformer: droppable(),
    );
    on<MasterPaymentRequestsRejectRequested>(
      _onReject,
      transformer: droppable(),
    );
    on<MasterPaymentRequestsPolicyDeclined>(_onPolicyDeclined);
  }

  final MasterKidsRepository _master;
  final KidsRepository _kids;

  Future<void> _onStarted(
    MasterPaymentRequestsStarted event,
    Emitter<MasterPaymentRequestsState> emit,
  ) async {
    await _reload(emit);
  }

  void _onDismissed(
    MasterPaymentRequestsErrorDismissed event,
    Emitter<MasterPaymentRequestsState> emit,
  ) {
    emit(state.copyWith(clearError: true));
  }

  void _onPolicyDeclined(
    MasterPaymentRequestsPolicyDeclined event,
    Emitter<MasterPaymentRequestsState> emit,
  ) {
    emit(state.copyWith(clearActing: true, clearPending: true));
  }

  Future<void> _onApprove(
    MasterPaymentRequestsApproveRequested event,
    Emitter<MasterPaymentRequestsState> emit,
  ) async {
    emit(state.copyWith(actingId: event.request.id));
    final businessId = event.request.businessId;
    if (businessId != null) {
      final policyResult = await _kids.reservationPolicy(businessId);
      if (isClosed || emit.isDone) return;
      switch (policyResult) {
        case Failure(:final error):
          emit(
            state.copyWith(
              clearActing: true,
              error: UserErrorMessage.from(error),
            ),
          );
          return;
        case Success(:final value):
          if (value.acceptanceRequired) {
            emit(
              state.copyWith(
                actingId: event.request.id,
                pendingPolicy: value,
                pendingRequest: event.request,
                policyNonce: state.policyNonce + 1,
              ),
            );
            return;
          }
      }
    }
    await _issueApproval(event.request, emit);
  }

  Future<void> _onPolicyAccepted(
    MasterPaymentRequestsPolicyAccepted event,
    Emitter<MasterPaymentRequestsState> emit,
  ) async {
    final request = state.pendingRequest;
    final policy = state.pendingPolicy;
    final businessId = request?.businessId;
    if (request == null || policy == null || businessId == null) {
      emit(state.copyWith(clearActing: true, clearPending: true));
      return;
    }
    final acceptance = await _master.acceptReservationPolicy(
      AcceptReservationPolicyCommand(
        paymentRequestId: request.id,
        commerceId: businessId,
        policyVersion: policy.version,
        idempotencyKey: IdempotencyKey.generate('policy'),
      ),
    );
    if (isClosed || emit.isDone) return;
    switch (acceptance) {
      case Failure(:final error):
        emit(
          state.copyWith(
            clearActing: true,
            clearPending: true,
            error: UserErrorMessage.from(error),
          ),
        );
      case Success():
        await _issueApproval(request, emit);
    }
  }

  Future<void> _onReject(
    MasterPaymentRequestsRejectRequested event,
    Emitter<MasterPaymentRequestsState> emit,
  ) async {
    emit(state.copyWith(actingId: event.id));
    final result = await _master.rejectPaymentRequest(
      event.id,
      reason: event.reason,
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Failure(:final error):
        emit(
          state.copyWith(
            clearActing: true,
            error: UserErrorMessage.from(error),
          ),
        );
      case Success():
        await _reload(emit, clearActing: true);
    }
  }

  Future<void> _issueApproval(
    PaymentRequest request,
    Emitter<MasterPaymentRequestsState> emit,
  ) async {
    final result = await _master.approvePaymentRequest(request.id);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Failure(:final error):
        emit(
          state.copyWith(
            clearActing: true,
            clearPending: true,
            error: UserErrorMessage.from(error),
          ),
        );
      case Success(:final value):
        emit(
          state.copyWith(
            issued: value,
            issuedNonce: state.issuedNonce + 1,
            clearPending: true,
          ),
        );
        await _reload(emit, clearActing: true);
    }
  }

  Future<void> _reload(
    Emitter<MasterPaymentRequestsState> emit, {
    bool clearActing = false,
  }) async {
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _master.pendingPaymentRequests();
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            loading: false,
            items: value,
            clearError: true,
            clearActing: clearActing,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            loading: false,
            error: UserErrorMessage.from(error),
            clearActing: clearActing,
          ),
        );
    }
  }
}
