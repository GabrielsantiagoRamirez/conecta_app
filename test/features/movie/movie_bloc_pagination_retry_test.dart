import 'package:ciervo_clud/core/errors/app_exception.dart';
import 'package:ciervo_clud/core/result/result.dart';
import 'package:ciervo_clud/features/movie/domain/models/movie_commands.dart';
import 'package:ciervo_clud/features/movie/domain/models/movie_models.dart';
import 'package:ciervo_clud/features/movie/domain/repositories/movie_repository.dart';
import 'package:ciervo_clud/features/movie/presentation/bloc/movie_bloc.dart';
import 'package:ciervo_clud/features/movie/presentation/bloc/movie_event.dart';
import 'package:ciervo_clud/features/movie/presentation/cubit/movie_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'pagina catálogo e historial incrementalmente y conserva filtro Kid',
    () async {
      final repository = _PagingRepository();
      final bloc = MovieBloc(repository);

      bloc.add(const MovieLoadCatalog(maximumMinimumAge: 12));
      await bloc.stream.firstWhere((state) => state.movies.length == 1);
      bloc.add(const MovieLoadMoreCatalog());
      await bloc.stream.firstWhere((state) => state.movies.length == 2);
      bloc.add(const MovieLoadHistory());
      await bloc.stream.firstWhere((state) => state.history.length == 1);
      bloc.add(const MovieLoadMoreHistory());
      await bloc.stream.firstWhere((state) => state.history.length == 2);

      expect(bloc.state.movies.map((item) => item.title), [
        'Película 1',
        'Película 2',
      ]);
      expect(bloc.state.history, hasLength(2));
      expect(repository.catalogCalls, [(1, 12), (2, 12)]);
      expect(repository.historyPages, [1, 2]);
      await bloc.close();
    },
  );

  test('retry de creación reutiliza el mismo comando idempotente', () async {
    final repository = _RetryRepository();
    final bloc = MovieBloc(repository);
    final command = CreateMovieRequestCommand(
      conversationId: 44,
      showtimeId: '33333333-3333-3333-3333-333333333333',
      ticketCount: 2,
      idempotencyKey: 'movie-request-stable-0001',
    );

    bloc.add(MovieCreateRequest(command));
    await bloc.stream.firstWhere((state) => state.status == MovieUiStatus.error);
    expect(bloc.state.status, MovieUiStatus.error);
    bloc.add(MovieCreateRequest(command));
    await bloc.stream.firstWhere(
      (state) => state.status == MovieUiStatus.success,
    );

    expect(bloc.state.request?.status, MovieRequestStatus.pending);
    expect(repository.keys, [
      'movie-request-stable-0001',
      'movie-request-stable-0001',
    ]);
    await bloc.close();
  });

  test('expone estados UI diferenciados para 409 y 410', () async {
    final conflict = MovieBloc(_QrErrorRepository(409));
    final expired = MovieBloc(_QrErrorRepository(410));
    final token = List.filled(20, 'x').join();

    conflict.add(MovieConsumeQr(token));
    await conflict.stream.firstWhere(
      (state) => state.status == MovieUiStatus.conflict,
    );
    expired.add(MovieConsumeQr(token));
    await expired.stream.firstWhere(
      (state) => state.status == MovieUiStatus.expired,
    );

    expect(conflict.state.status, MovieUiStatus.conflict);
    expect(expired.state.status, MovieUiStatus.expired);
    await conflict.close();
    await expired.close();
  });
}

class _PagingRepository implements MovieRepository {
  final List<(int, int?)> catalogCalls = [];
  final List<int> historyPages = [];

  @override
  Future<Result<MoviePage>> movies({
    int page = 1,
    int pageSize = 20,
    int? maximumMinimumAge,
    String? search,
  }) async {
    catalogCalls.add((page, maximumMinimumAge));
    return Success(
      MoviePage(
        page: page,
        pageSize: pageSize,
        total: 2,
        totalPages: 2,
        items: [
          MovieSummary(
            id: '$page',
            title: 'Película $page',
            minimumAge: 7,
            durationMinutes: 90,
            language: 'ES',
          ),
        ],
      ),
    );
  }

  @override
  Future<Result<MovieHistoryPage>> history({
    int page = 1,
    int pageSize = 20,
  }) async {
    historyPages.add(page);
    return Success(
      MovieHistoryPage(
        page: page,
        pageSize: pageSize,
        total: 2,
        totalPages: 2,
        items: [_history('$page')],
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RetryRepository implements MovieRepository {
  final List<String> keys = [];

  @override
  Future<Result<MovieRequest>> createRequest(
    CreateMovieRequestCommand command,
  ) async {
    keys.add(command.idempotencyKey);
    if (keys.length == 1) {
      return const Failure(
        AppException(message: 'Error temporal', statusCode: 500),
      );
    }
    return Success(_request());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _QrErrorRepository implements MovieRepository {
  _QrErrorRepository(this.statusCode);
  final int statusCode;

  @override
  Future<Result<MovieQrConsumption>> consumeQr(
    ConsumeMovieQrCommand command,
  ) async => Failure(
    AppException(
      message: statusCode == 409 ? 'QR ya consumido' : 'QR vencido',
      statusCode: statusCode,
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MovieRequest _request() => const MovieRequest(
  id: 'request-1',
  movieId: 'movie-1',
  cinemaId: 'cinema-1',
  showtimeId: '33333333-3333-3333-3333-333333333333',
  ticketCount: 2,
  amount: 20000,
  currency: 'COP',
  status: MovieRequestStatus.pending,
);

MovieHistory _history(String id) => MovieHistory(
  reservation: MovieReservation(
    id: id,
    movieId: 'movie-$id',
    movieTitle: 'Película $id',
    cinemaId: 'cinema',
    cinemaName: 'Cine',
    hallId: 'hall',
    hallName: 'Sala',
    ticketCount: 1,
    totalAmount: 10000,
    currency: 'COP',
    status: MovieReservationStatus.confirmed,
    seats: const [],
  ),
  admissionQrIssued: true,
  admissionConsumed: false,
);
