import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import 'reservation_prepayment_event.dart';
import 'reservation_prepayment_state.dart';

export 'reservation_prepayment_event.dart';

class ReservationPrepaymentBloc
    extends Bloc<ReservationPrepaymentEvent, ReservationPrepaymentState> {
  ReservationPrepaymentBloc(this._payments)
    : super(const ReservationPrepaymentState()) {
    on<ReservationPrepaymentCreate>(_onCreate, transformer: droppable());
    on<ReservationPrepaymentCheck>(_onCheck, transformer: droppable());
  }

  final PaymentsRepository _payments;
  final String _idempotencyKey = IdempotencyKey.generate();

  Future<void> _onCreate(
    ReservationPrepaymentCreate event,
    Emitter<ReservationPrepaymentState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ReservationPrepaymentStatus.loading,
        clearError: true,
      ),
    );
    final result = await _payments.createBookingPayment(
      bookingId: event.bookingId,
      businessId: event.businessId,
      idempotencyKey: _idempotencyKey,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (intent) => emit(
        state.copyWith(
          status: ReservationPrepaymentStatus.loaded,
          intent: intent,
          openCheckoutToken: state.openCheckoutToken + 1,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: ReservationPrepaymentStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onCheck(
    ReservationPrepaymentCheck event,
    Emitter<ReservationPrepaymentState> emit,
  ) async {
    final intent = state.intent;
    if (intent == null || state.busy) return;
    emit(
      state.copyWith(
        status: ReservationPrepaymentStatus.submitting,
        clearError: true,
      ),
    );
    final result = await _payments.pollIntent(
      intent.id,
      interval: const Duration(seconds: 2),
      maxAttempts: 15,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (finalIntent) {
        if (finalIntent.isApproved) {
          emit(
            state.copyWith(
              status: ReservationPrepaymentStatus.loaded,
              intent: finalIntent,
              approvedToken: state.approvedToken + 1,
              clearError: true,
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            status: ReservationPrepaymentStatus.loaded,
            intent: finalIntent,
            errorMessage: finalIntent.isRejected
                ? 'El pago fue rechazado. Puedes intentar de nuevo.'
                : 'El anticipo sigue ${finalIntent.statusLabel.toLowerCase()}.',
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: ReservationPrepaymentStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }
}
