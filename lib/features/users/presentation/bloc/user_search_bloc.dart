import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../friends/data/friends_repository.dart';
import '../../../safety/data/services/safety_filter_cache.dart';
import '../../../safety/domain/repositories/safety_repository.dart';
import '../../data/user_search_repository.dart';
import '../../domain/entities/user_search_result.dart';
import '../../../../core/contacts/contacts_matcher.dart';

sealed class UserSearchEvent {
  const UserSearchEvent();
}

final class UserSearchStarted extends UserSearchEvent {
  const UserSearchStarted();
}

final class UserSearchQuery extends UserSearchEvent {
  const UserSearchQuery(this.query);

  final String query;
}

final class UserSearchMatchContacts extends UserSearchEvent {
  const UserSearchMatchContacts();
}

final class UserSearchSetCountries extends UserSearchEvent {
  const UserSearchSetCountries(this.includeOtherCountries);

  final bool includeOtherCountries;
}

final class UserSearchContactsDenied extends UserSearchEvent {
  const UserSearchContactsDenied();
}

final class UserSearchAddFriend extends UserSearchEvent {
  const UserSearchAddFriend(this.userId);

  final String userId;
}

final class UserSearchClearBusy extends UserSearchEvent {
  const UserSearchClearBusy();
}

enum UserSearchStatus { initial, loading, loaded, failure }

class UserSearchState {
  const UserSearchState({
    this.status = UserSearchStatus.initial,
    this.results = const [],
    this.errorMessage,
    this.isValidationHint = false,
    this.contactsPermissionDenied = false,
    this.includeOtherCountries = false,
    this.openingUserId,
    this.notice,
    this.noticeSeq = 0,
  });

  final UserSearchStatus status;
  final List<UserSearchResult> results;
  final String? errorMessage;
  final bool isValidationHint;
  final bool contactsPermissionDenied;
  final bool includeOtherCountries;
  final String? openingUserId;
  final String? notice;
  final int noticeSeq;

  bool get loading => status == UserSearchStatus.loading;

  UserSearchState copyWith({
    UserSearchStatus? status,
    List<UserSearchResult>? results,
    String? errorMessage,
    bool? isValidationHint,
    bool? contactsPermissionDenied,
    bool? includeOtherCountries,
    String? openingUserId,
    String? notice,
    int? noticeSeq,
    bool clearError = false,
    bool clearBusy = false,
  }) {
    return UserSearchState(
      status: status ?? this.status,
      results: results ?? this.results,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      isValidationHint: isValidationHint ?? this.isValidationHint,
      contactsPermissionDenied:
          contactsPermissionDenied ?? this.contactsPermissionDenied,
      includeOtherCountries:
          includeOtherCountries ?? this.includeOtherCountries,
      openingUserId: clearBusy ? null : openingUserId ?? this.openingUserId,
      notice: notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class UserSearchBloc extends Bloc<UserSearchEvent, UserSearchState> {
  UserSearchBloc(this._repository, this._friends, this._safety)
    : super(const UserSearchState()) {
    on<UserSearchStarted>(_onDirectory);
    on<UserSearchQuery>(_onSearch, transformer: restartable());
    on<UserSearchMatchContacts>(_onMatch);
    on<UserSearchSetCountries>(
      (event, emit) => emit(
        state.copyWith(includeOtherCountries: event.includeOtherCountries),
      ),
    );
    on<UserSearchContactsDenied>(
      (event, emit) => emit(
        state.copyWith(
          status: UserSearchStatus.loaded,
          contactsPermissionDenied: true,
          results: const [],
          isValidationHint: false,
        ),
      ),
    );
    on<UserSearchAddFriend>(_onAdd, transformer: droppable());
    on<UserSearchClearBusy>((_, emit) => emit(state.copyWith(clearBusy: true)));
  }

  final UserSearchRepository _repository;
  final FriendsRepository _friends;
  final SafetyRepository _safety;

  List<UserSearchResult> _visible(List<UserSearchResult> items) {
    final cache = getIt<SafetyFilterCache>();
    return items.where((user) => !cache.isUserBlocked(user.userId)).toList();
  }

  Future<void> _onDirectory(
    UserSearchStarted event,
    Emitter<UserSearchState> emit,
  ) async {
    emit(
      state.copyWith(
        status: UserSearchStatus.loading,
        clearError: true,
        isValidationHint: false,
        contactsPermissionDenied: false,
      ),
    );
    await _safety.refreshLocalFilters();
    final result = await _repository.contacts();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: UserSearchStatus.loaded,
          results: _visible(items),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: UserSearchStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          results: const [],
        ),
      ),
    );
  }

  Future<void> _onSearch(
    UserSearchQuery event,
    Emitter<UserSearchState> emit,
  ) async {
    final query = event.query.trim();
    if (query.isEmpty) {
      add(const UserSearchStarted());
      return;
    }
    if (query.length < 2) {
      emit(
        state.copyWith(
          status: UserSearchStatus.loaded,
          errorMessage: 'Escribe al menos 2 caracteres para buscar.',
          isValidationHint: true,
          results: const [],
          contactsPermissionDenied: false,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        status: UserSearchStatus.loading,
        clearError: true,
        isValidationHint: false,
        contactsPermissionDenied: false,
      ),
    );
    double? latitude;
    double? longitude;
    try {
      final location = await getIt<LocationService>().currentLocation();
      latitude = location.latitude;
      longitude = location.longitude;
    } catch (_) {}
    final result = await _repository.search(
      query: query,
      includeOtherCountries: state.includeOtherCountries,
      latitude: latitude,
      longitude: longitude,
      sortBy: 'distance',
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: UserSearchStatus.loaded,
          results: _visible(items),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: UserSearchStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          results: const [],
        ),
      ),
    );
  }

  Future<void> _onMatch(
    UserSearchMatchContacts event,
    Emitter<UserSearchState> emit,
  ) async {
    emit(
      state.copyWith(
        status: UserSearchStatus.loading,
        clearError: true,
        isValidationHint: false,
        contactsPermissionDenied: false,
      ),
    );
    final result = await getIt<ContactsMatcher>().matchDeviceContacts();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) {
        final visible = _visible(items);
        emit(
          state.copyWith(
            status: UserSearchStatus.loaded,
            results: visible,
            errorMessage: visible.isEmpty
                ? 'No encontramos contactos registrados en Ciervo.'
                : null,
            clearError: visible.isNotEmpty,
            isValidationHint: visible.isEmpty,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: UserSearchStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          results: const [],
          isValidationHint: false,
        ),
      ),
    );
  }

  Future<void> _onAdd(
    UserSearchAddFriend event,
    Emitter<UserSearchState> emit,
  ) async {
    if (state.openingUserId != null) return;
    emit(state.copyWith(openingUserId: event.userId));
    final result = await _friends.addFriend(userId: event.userId);
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(clearBusy: true));
    result.when(
      success: (_) => emit(
        state.copyWith(
          notice: 'Solicitud enviada. El chat se abre cuando acepte.',
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
