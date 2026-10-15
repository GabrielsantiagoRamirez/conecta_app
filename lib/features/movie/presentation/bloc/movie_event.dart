import '../../domain/models/movie_commands.dart';
import '../../domain/models/movie_models.dart';

sealed class MovieEvent {
  const MovieEvent();
}

final class MovieLoadCatalog extends MovieEvent {
  const MovieLoadCatalog({this.search, this.maximumMinimumAge});

  final String? search;
  final int? maximumMinimumAge;
}

final class MovieLoadMoreCatalog extends MovieEvent {
  const MovieLoadMoreCatalog();
}

final class MovieLoadShowtimes extends MovieEvent {
  const MovieLoadShowtimes(this.movieId);

  final String movieId;
}

final class MovieLoadSeats extends MovieEvent {
  const MovieLoadSeats(this.showtimeId);

  final String showtimeId;
}

final class MovieToggleSeat extends MovieEvent {
  const MovieToggleSeat(this.seat, {required this.ticketCount});

  final MovieSeat seat;
  final int ticketCount;
}

final class MovieSetSelectedSeatCodes extends MovieEvent {
  const MovieSetSelectedSeatCodes(this.codes);

  final Iterable<String> codes;
}

final class MovieCreateRequest extends MovieEvent {
  const MovieCreateRequest(this.command);

  final CreateMovieRequestCommand command;
}

final class MovieLoadRequest extends MovieEvent {
  const MovieLoadRequest(this.requestId);

  final String requestId;
}

final class MovieApproveRequest extends MovieEvent {
  const MovieApproveRequest(this.requestId);

  final String requestId;
}

final class MovieRejectRequest extends MovieEvent {
  const MovieRejectRequest(this.requestId, this.reason);

  final String requestId;
  final String? reason;
}

final class MovieCancelRequest extends MovieEvent {
  const MovieCancelRequest(this.requestId);

  final String requestId;
}

final class MovieCreateReservation extends MovieEvent {
  const MovieCreateReservation(this.command);

  final CreateMovieReservationCommand command;
}

final class MovieHoldSelectedSeats extends MovieEvent {
  const MovieHoldSelectedSeats();
}

final class MoviePayReservation extends MovieEvent {
  const MoviePayReservation(this.command);

  final PayMovieReservationCommand command;
}

final class MoviePayReservationById extends MovieEvent {
  const MoviePayReservationById(this.reservationId, this.command);

  final String reservationId;
  final PayMovieReservationCommand command;
}

final class MovieIssueQr extends MovieEvent {
  const MovieIssueQr(this.reservationId);

  final String reservationId;
}

final class MovieDismissQr extends MovieEvent {
  const MovieDismissQr();
}

final class MovieConsumeQr extends MovieEvent {
  MovieConsumeQr(String token) : command = ConsumeMovieQrCommand(token);

  final ConsumeMovieQrCommand command;
}

final class MovieLoadHistory extends MovieEvent {
  const MovieLoadHistory();
}

final class MovieLoadMoreHistory extends MovieEvent {
  const MovieLoadMoreHistory();
}
