import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/booking_repository.dart';
import '../../domain/entities/booking.dart';
import 'reservations_event.dart';
import 'reservations_state.dart';

export 'reservations_event.dart';

class ReservationsBloc extends Bloc<ReservationsEvent, ReservationsState> {
  ReservationsBloc(this._repository) : super(const ReservationsState()) {
    on<ReservationsLoad>(_onLoad, transformer: restartable());
    on<ReservationsLookup>(_onLookup, transformer: restartable());
    on<ReservationsInviteGuests>(_onInvite, transformer: droppable());
    on<ReservationsRespondGuest>(_onRespond, transformer: droppable());
  }

  final BookingRepository _repository;

  Future<void> _onLoad(
    ReservationsLoad event,
    Emitter<ReservationsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ReservationsStatus.loading,
        clearError: true,
        clearBusy: true,
      ),
    );
    final result = await _repository.getMine();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (bookings) => emit(
        state.copyWith(
          status: bookings.isEmpty
              ? ReservationsStatus.empty
              : ReservationsStatus.loaded,
          bookings: bookings,
          clearError: true,
          clearBusy: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: ReservationsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          clearBusy: true,
        ),
      ),
    );
  }

  Future<void> _onLookup(
    ReservationsLookup event,
    Emitter<ReservationsState> emit,
  ) async {
    final result = await _repository.lookup(event.query);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (booking) => emit(
        state.copyWith(
          lookupBooking: booking,
          notice: ReservationsNotice.lookupFound,
          clearNoticeMessage: true,
          noticeToken: state.noticeToken + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          clearLookup: true,
          notice: ReservationsNotice.lookupFailed,
          noticeMessage: UserErrorMessage.from(error),
          noticeToken: state.noticeToken + 1,
        ),
      ),
    );
  }

  Future<void> _onInvite(
    ReservationsInviteGuests event,
    Emitter<ReservationsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: state.bookings.isEmpty
            ? ReservationsStatus.empty
            : ReservationsStatus.submitting,
        busyBookingId: event.bookingId,
      ),
    );
    final result = await _repository.inviteGuests(
      bookingId: event.bookingId,
      userIds: event.userIds,
      ciervoUserCodes: event.ciervoUserCodes,
    );
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (guests) async {
        _applyGuests(emit, event.bookingId, guests);
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            notice: ReservationsNotice.invited,
            noticeMessage: 'Invitación enviada.',
            noticeToken: state.noticeToken + 1,
            clearBusy: true,
            status: state.bookings.isEmpty
                ? ReservationsStatus.empty
                : ReservationsStatus.loaded,
          ),
        );
        await _reloadQuiet(emit);
      },
      failure: (error) async {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            status: state.bookings.isEmpty
                ? ReservationsStatus.empty
                : ReservationsStatus.loaded,
            notice: ReservationsNotice.failed,
            noticeMessage: UserErrorMessage.from(error),
            noticeToken: state.noticeToken + 1,
            clearBusy: true,
          ),
        );
      },
    );
  }

  Future<void> _onRespond(
    ReservationsRespondGuest event,
    Emitter<ReservationsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ReservationsStatus.submitting,
        busyBookingId: event.bookingId,
      ),
    );
    final result = await _repository.respondGuest(
      bookingId: event.bookingId,
      accept: event.accept,
    );
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (_) async {
        emit(
          state.copyWith(
            notice: event.accept
                ? ReservationsNotice.accepted
                : ReservationsNotice.rejected,
            noticeMessage: event.accept
                ? 'Invitación aceptada.'
                : 'Invitación rechazada.',
            noticeToken: state.noticeToken + 1,
            clearBusy: true,
            status: ReservationsStatus.loaded,
          ),
        );
        await _reloadQuiet(emit);
      },
      failure: (error) async {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            status: state.bookings.isEmpty
                ? ReservationsStatus.empty
                : ReservationsStatus.loaded,
            notice: ReservationsNotice.failed,
            noticeMessage: UserErrorMessage.from(error),
            noticeToken: state.noticeToken + 1,
            clearBusy: true,
          ),
        );
      },
    );
  }

  void _applyGuests(
    Emitter<ReservationsState> emit,
    int bookingId,
    List<BookingGuest> guests,
  ) {
    final bookings = state.bookings
        .map((booking) {
          if (booking.id != bookingId) return booking;
          return Booking(
            id: booking.id,
            publicCode: booking.publicCode,
            status: booking.status,
            bookingType: booking.bookingType,
            peopleCount: booking.peopleCount,
            currency: booking.currency,
            businessId: booking.businessId,
            bookingDate: booking.bookingDate,
            businessName: booking.businessName,
            categoryName: booking.categoryName,
            city: booking.city,
            time: booking.time,
            businessLogoUrl: booking.businessLogoUrl,
            totalAmount: booking.totalAmount,
            requiresPrepayment: booking.requiresPrepayment,
            prepaymentAmount: booking.prepaymentAmount,
            qrId: booking.qrId,
            qrPayload: booking.qrPayload,
            qrExpiresAt: booking.qrExpiresAt,
            confirmation: booking.confirmation,
            conversationId: booking.conversationId,
            role: booking.role,
            guestStatus: booking.guestStatus,
            guests: guests,
          );
        })
        .toList(growable: false);
    emit(state.copyWith(bookings: bookings));
  }

  Future<void> _reloadQuiet(Emitter<ReservationsState> emit) async {
    final result = await _repository.getMine();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (bookings) => emit(
        state.copyWith(
          status: bookings.isEmpty
              ? ReservationsStatus.empty
              : ReservationsStatus.loaded,
          bookings: bookings,
          clearBusy: true,
        ),
      ),
      failure: (_) {},
    );
  }
}
