import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/models/movie_commands.dart';
import '../../domain/repositories/movie_repository.dart';
import '../cubit/movie_state.dart';
import 'movie_event.dart';

class MovieBloc extends Bloc<MovieEvent, MovieState> {
  MovieBloc(this._repository) : super(const MovieState()) {
    on<MovieLoadCatalog>(_onLoadCatalog, transformer: restartable());
    on<MovieLoadMoreCatalog>(_onLoadMoreCatalog, transformer: sequential());
    on<MovieLoadShowtimes>(_onLoadShowtimes);
    on<MovieLoadSeats>(_onLoadSeats);
    on<MovieToggleSeat>(_onToggleSeat);
    on<MovieSetSelectedSeatCodes>(_onSetSelectedSeatCodes);
    on<MovieCreateRequest>(_onCreateRequest);
    on<MovieLoadRequest>(_onLoadRequest);
    on<MovieApproveRequest>(_onApproveRequest, transformer: droppable());
    on<MovieRejectRequest>(_onRejectRequest, transformer: droppable());
    on<MovieCancelRequest>(_onCancelRequest);
    on<MovieCreateReservation>(_onCreateReservation);
    on<MovieHoldSelectedSeats>(_onHoldSelectedSeats);
    on<MoviePayReservation>(_onPayReservation, transformer: droppable());
    on<MoviePayReservationById>(
      _onPayReservationById,
      transformer: droppable(),
    );
    on<MovieIssueQr>(_onIssueQr);
    on<MovieDismissQr>(_onDismissQr);
    on<MovieConsumeQr>(_onConsumeQr);
    on<MovieLoadHistory>(_onLoadHistory);
    on<MovieLoadMoreHistory>(_onLoadMoreHistory, transformer: sequential());
  }

  final MovieRepository _repository;
  static const _pageSize = 20;
  String? _catalogSearch;
  int? _maximumMinimumAge;

  bool _open(Emitter<MovieState> emit) => !isClosed && !emit.isDone;

  Future<void> _onLoadCatalog(
    MovieLoadCatalog event,
    Emitter<MovieState> emit,
  ) async {
    _catalogSearch = event.search;
    _maximumMinimumAge = event.maximumMinimumAge;
    _loading(emit);
    final result = await _repository.movies(
      page: 1,
      pageSize: _pageSize,
      search: event.search,
      maximumMinimumAge: event.maximumMinimumAge,
    );
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (page) => state.copyWith(
        status: page.items.isEmpty ? MovieUiStatus.empty : MovieUiStatus.success,
        movies: page.items,
        catalogPage: page.page,
        catalogTotalPages: page.totalPages,
        isLoadingMoreCatalog: false,
        clearError: true,
      ),
    );
  }

  Future<void> _onLoadMoreCatalog(
    MovieLoadMoreCatalog event,
    Emitter<MovieState> emit,
  ) async {
    if (!state.hasMoreCatalog || state.isLoadingMoreCatalog) return;
    emit(state.copyWith(isLoadingMoreCatalog: true, clearError: true));
    final result = await _repository.movies(
      page: state.catalogPage + 1,
      pageSize: _pageSize,
      search: _catalogSearch,
      maximumMinimumAge: _maximumMinimumAge,
    );
    if (!_open(emit)) return;
    result.when(
      success: (page) => emit(
        state.copyWith(
          status: MovieUiStatus.success,
          movies: [...state.movies, ...page.items],
          catalogPage: page.page,
          catalogTotalPages: page.totalPages,
          isLoadingMoreCatalog: false,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          isLoadingMoreCatalog: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onLoadShowtimes(
    MovieLoadShowtimes event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.showtimes(event.movieId);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (items) => state.copyWith(
        status: items.isEmpty ? MovieUiStatus.empty : MovieUiStatus.success,
        showtimes: items,
        clearError: true,
      ),
    );
  }

  Future<void> _onLoadSeats(
    MovieLoadSeats event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.seats(event.showtimeId);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (items) => state.copyWith(
        status: items.isEmpty ? MovieUiStatus.empty : MovieUiStatus.success,
        seats: items,
        selectedSeatCodes: const {},
        clearError: true,
      ),
    );
  }

  void _onToggleSeat(MovieToggleSeat event, Emitter<MovieState> emit) {
    final seat = event.seat;
    if (!seat.available) return;
    final selected = {...state.selectedSeatCodes};
    if (!selected.remove(seat.code)) {
      if (selected.length >= event.ticketCount) return;
      selected.add(seat.code);
    }
    emit(state.copyWith(selectedSeatCodes: selected));
  }

  void _onSetSelectedSeatCodes(
    MovieSetSelectedSeatCodes event,
    Emitter<MovieState> emit,
  ) {
    emit(state.copyWith(selectedSeatCodes: Set.unmodifiable(event.codes)));
  }

  Future<void> _onCreateRequest(
    MovieCreateRequest event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.createRequest(event.command);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        request: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onLoadRequest(
    MovieLoadRequest event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.request(event.requestId);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        request: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onApproveRequest(
    MovieApproveRequest event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.approveRequest(
      event.requestId,
      const DecideMovieRequestCommand(),
    );
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        request: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onRejectRequest(
    MovieRejectRequest event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.rejectRequest(
      event.requestId,
      DecideMovieRequestCommand(reason: event.reason),
    );
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        request: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onCancelRequest(
    MovieCancelRequest event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.cancelRequest(event.requestId);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        request: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onCreateReservation(
    MovieCreateReservation event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.createReservation(event.command);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        reservation: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onHoldSelectedSeats(
    MovieHoldSelectedSeats event,
    Emitter<MovieState> emit,
  ) async {
    final reservation = state.reservation;
    if (reservation == null ||
        state.selectedSeatCodes.length != reservation.ticketCount) {
      emit(
        state.copyWith(
          status: MovieUiStatus.error,
          errorMessage: 'Selecciona exactamente los asientos de la reserva.',
        ),
      );
      return;
    }
    _loading(emit);
    final result = await _repository.selectSeats(
      reservation.id,
      SelectMovieSeatsCommand.byCodes(state.selectedSeatCodes.toList()),
    );
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        reservation: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onPayReservation(
    MoviePayReservation event,
    Emitter<MovieState> emit,
  ) async {
    final reservation = state.reservation;
    if (reservation == null) return;
    _loading(emit);
    final result = await _repository.payReservation(reservation.id, event.command);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        reservation: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onPayReservationById(
    MoviePayReservationById event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.payReservation(
      event.reservationId,
      event.command,
    );
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        reservation: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onIssueQr(MovieIssueQr event, Emitter<MovieState> emit) async {
    final existing = _repository.qrInMemory(event.reservationId);
    if (existing != null) {
      emit(
        state.copyWith(
          status: MovieUiStatus.success,
          qr: existing,
          clearError: true,
        ),
      );
      return;
    }
    _loading(emit);
    final result = await _repository.issueQr(event.reservationId);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        qr: value,
        clearError: true,
      ),
    );
  }

  void _onDismissQr(MovieDismissQr event, Emitter<MovieState> emit) {
    final reservationId = state.qr?.reservationId;
    if (reservationId != null) _repository.forgetQr(reservationId);
    emit(state.copyWith(clearQr: true));
  }

  Future<void> _onConsumeQr(
    MovieConsumeQr event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.consumeQr(event.command);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (value) => state.copyWith(
        status: MovieUiStatus.success,
        consumption: value,
        clearError: true,
      ),
    );
  }

  Future<void> _onLoadHistory(
    MovieLoadHistory event,
    Emitter<MovieState> emit,
  ) async {
    _loading(emit);
    final result = await _repository.history(page: 1, pageSize: _pageSize);
    if (!_open(emit)) return;
    _emitResult(
      emit,
      result,
      (page) => state.copyWith(
        status: page.items.isEmpty ? MovieUiStatus.empty : MovieUiStatus.success,
        history: page.items,
        historyPage: page.page,
        historyTotalPages: page.totalPages,
        isLoadingMoreHistory: false,
        clearError: true,
      ),
    );
  }

  Future<void> _onLoadMoreHistory(
    MovieLoadMoreHistory event,
    Emitter<MovieState> emit,
  ) async {
    if (!state.hasMoreHistory || state.isLoadingMoreHistory) return;
    emit(state.copyWith(isLoadingMoreHistory: true, clearError: true));
    final result = await _repository.history(
      page: state.historyPage + 1,
      pageSize: _pageSize,
    );
    if (!_open(emit)) return;
    result.when(
      success: (page) => emit(
        state.copyWith(
          status: MovieUiStatus.success,
          history: [...state.history, ...page.items],
          historyPage: page.page,
          historyTotalPages: page.totalPages,
          isLoadingMoreHistory: false,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          isLoadingMoreHistory: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _loading(Emitter<MovieState> emit) =>
      emit(state.copyWith(status: MovieUiStatus.loading, clearError: true));

  void _emitResult<T>(
    Emitter<MovieState> emit,
    Result<T> result,
    MovieState Function(T value) onSuccess,
  ) {
    if (!_open(emit)) return;
    result.when(
      success: (value) => emit(onSuccess(value)),
      failure: (error) => emit(
        state.copyWith(
          status: _statusFor(error),
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  MovieUiStatus _statusFor(Object error) {
    if (error is! AppException) return MovieUiStatus.error;
    return switch (error.statusCode) {
      403 => MovieUiStatus.forbidden,
      409 => MovieUiStatus.conflict,
      410 => MovieUiStatus.expired,
      null => MovieUiStatus.offline,
      _ => MovieUiStatus.error,
    };
  }
}
