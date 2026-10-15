import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/session/auth_token_claims.dart';
import '../../../../core/session/session_manager.dart';
import '../../data/friends_models.dart';
import '../../data/friends_repository.dart';

sealed class FriendsEvent {
  const FriendsEvent();
}

final class FriendsStarted extends FriendsEvent {
  const FriendsStarted({this.query = '', this.chatPicker = false});

  final String query;
  final bool chatPicker;
}

final class FriendsSearch extends FriendsEvent {
  const FriendsSearch({
    required this.query,
    required this.chatPicker,
    required this.allowStrangers,
    required this.international,
  });

  final String query;
  final bool chatPicker;
  final bool allowStrangers;
  final bool international;
}

final class FriendsSetSearchFlags extends FriendsEvent {
  const FriendsSetSearchFlags({this.allowStrangers, this.international});

  final bool? allowStrangers;
  final bool? international;
}

final class FriendsSetPrivacyFlags extends FriendsEvent {
  const FriendsSetPrivacyFlags({this.strangers, this.international});

  final bool? strangers;
  final bool? international;
}

final class FriendsAdd extends FriendsEvent {
  const FriendsAdd(this.userId);

  final String userId;
}

final class FriendsAccept extends FriendsEvent {
  const FriendsAccept({required this.friendshipId, required this.needsTutor});

  final int friendshipId;
  final bool needsTutor;
}

final class FriendsReject extends FriendsEvent {
  const FriendsReject(this.friendshipId);

  final int friendshipId;
}

final class FriendsSavePrivacy extends FriendsEvent {
  const FriendsSavePrivacy();
}

final class FriendsSyncContacts extends FriendsEvent {
  const FriendsSyncContacts(this.phones);

  final List<Map<String, String>> phones;
}

final class FriendsClearBusy extends FriendsEvent {
  const FriendsClearBusy();
}

enum FriendsStatus { initial, loading, loaded, failure }

class FriendsState {
  const FriendsState({
    this.status = FriendsStatus.initial,
    this.friends = const [],
    this.requests = const [],
    this.hits = const [],
    this.onCiervo = const [],
    this.settings = const SocialPrivacySettings(),
    this.privacyStrangers = false,
    this.privacyInternational = false,
    this.searchAllowStrangers = true,
    this.searchInternational = false,
    this.searching = false,
    this.searchHint,
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
    this.busyUserId,
    this.isKid = false,
    this.chatPicker = false,
  });

  final FriendsStatus status;
  final List<FriendProfile> friends;
  final List<FriendProfile> requests;
  final List<FriendProfile> hits;
  final List<PhoneContactMatch> onCiervo;
  final SocialPrivacySettings settings;
  final bool privacyStrangers;
  final bool privacyInternational;
  final bool searchAllowStrangers;
  final bool searchInternational;
  final bool searching;
  final String? searchHint;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;
  final String? busyUserId;
  final bool isKid;
  final bool chatPicker;

  FriendsState copyWith({
    FriendsStatus? status,
    List<FriendProfile>? friends,
    List<FriendProfile>? requests,
    List<FriendProfile>? hits,
    List<PhoneContactMatch>? onCiervo,
    SocialPrivacySettings? settings,
    bool? privacyStrangers,
    bool? privacyInternational,
    bool? searchAllowStrangers,
    bool? searchInternational,
    bool? searching,
    String? searchHint,
    String? errorMessage,
    String? notice,
    int? noticeSeq,
    String? busyUserId,
    bool? isKid,
    bool? chatPicker,
    bool clearError = false,
    bool clearHint = false,
    bool clearBusy = false,
    bool clearNotice = false,
  }) {
    return FriendsState(
      status: status ?? this.status,
      friends: friends ?? this.friends,
      requests: requests ?? this.requests,
      hits: hits ?? this.hits,
      onCiervo: onCiervo ?? this.onCiervo,
      settings: settings ?? this.settings,
      privacyStrangers: privacyStrangers ?? this.privacyStrangers,
      privacyInternational: privacyInternational ?? this.privacyInternational,
      searchAllowStrangers: searchAllowStrangers ?? this.searchAllowStrangers,
      searchInternational: searchInternational ?? this.searchInternational,
      searching: searching ?? this.searching,
      searchHint: clearHint ? null : searchHint ?? this.searchHint,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
      busyUserId: clearBusy ? null : busyUserId ?? this.busyUserId,
      isKid: isKid ?? this.isKid,
      chatPicker: chatPicker ?? this.chatPicker,
    );
  }
}

class FriendsBloc extends Bloc<FriendsEvent, FriendsState> {
  FriendsBloc(this._repository) : super(const FriendsState()) {
    on<FriendsStarted>(_onStarted);
    on<FriendsSearch>(_onSearch, transformer: restartable());
    on<FriendsSetSearchFlags>(_onSearchFlags);
    on<FriendsSetPrivacyFlags>(_onPrivacyFlags);
    on<FriendsAdd>(_onAdd, transformer: droppable());
    on<FriendsAccept>(_onAccept, transformer: droppable());
    on<FriendsReject>(_onReject, transformer: droppable());
    on<FriendsSavePrivacy>(_onSavePrivacy, transformer: droppable());
    on<FriendsSyncContacts>(_onSync);
    on<FriendsClearBusy>((_, emit) => emit(state.copyWith(clearBusy: true)));
  }

  final FriendsRepository _repository;

  Future<void> _onStarted(
    FriendsStarted event,
    Emitter<FriendsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: FriendsStatus.loading,
        clearError: true,
        chatPicker: event.chatPicker,
      ),
    );
    final token = await getIt<SessionManager>().accessToken();
    final isKid =
        token != null && AuthTokenClaims.fromJwt(token).routeKind == 'Kid';
    final friends = await _repository.list(
      query: event.query,
      chatPicker: event.chatPicker,
    );
    final requests = event.chatPicker ? null : await _repository.requests();
    final settings = event.chatPicker ? null : await _repository.settings();
    if (isClosed || emit.isDone) return;
    String? error;
    var friendItems = state.friends;
    var requestItems = state.requests;
    var privacy = state.settings;
    var strangers = state.privacyStrangers;
    var international = state.privacyInternational;
    friends.when(
      success: (page) => friendItems = page.items,
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    requests?.when(
      success: (page) => requestItems = page.items,
      failure: (failure) => error ??= UserErrorMessage.from(failure),
    );
    settings?.when(
      success: (value) {
        privacy = value;
        strangers = value.allowStrangerSearch;
        international = value.allowInternationalSearch;
      },
      failure: (_) {},
    );
    emit(
      state.copyWith(
        status: error == null ? FriendsStatus.loaded : FriendsStatus.failure,
        friends: friendItems,
        requests: requestItems,
        settings: privacy,
        privacyStrangers: strangers,
        privacyInternational: international,
        errorMessage: error,
        clearError: error == null,
        isKid: isKid,
      ),
    );
  }

  void _onSearchFlags(
    FriendsSetSearchFlags event,
    Emitter<FriendsState> emit,
  ) {
    emit(
      state.copyWith(
        searchAllowStrangers: event.allowStrangers,
        searchInternational: event.international,
      ),
    );
  }

  void _onPrivacyFlags(
    FriendsSetPrivacyFlags event,
    Emitter<FriendsState> emit,
  ) {
    emit(
      state.copyWith(
        privacyStrangers: event.strangers,
        privacyInternational: event.international,
      ),
    );
  }

  Future<void> _onSearch(
    FriendsSearch event,
    Emitter<FriendsState> emit,
  ) async {
    final query = event.query.trim();
    if (query.length < 2) {
      emit(
        state.copyWith(
          hits: const [],
          searchHint: 'Escribe al menos 2 letras para buscar.',
          searching: false,
        ),
      );
      return;
    }
    emit(state.copyWith(searching: true, clearHint: true, clearError: true));
    var settings = state.settings;
    if (!event.chatPicker &&
        event.international &&
        !settings.allowInternationalSearch) {
      final saved = await _repository.updateSettings(
        allowStrangerSearch: state.privacyStrangers,
        allowInternationalSearch: true,
        allowMessagesBeforeAccept: settings.allowMessagesBeforeAccept,
        whoCanContact: settings.whoCanContact,
      );
      if (isClosed || emit.isDone) return;
      saved.when(
        success: (value) => settings = value,
        failure: (_) {},
      );
    }
    final result = event.chatPicker
        ? await _repository.list(query: query, chatPicker: true)
        : await _repository.search(
            query: query,
            allowStrangers: event.allowStrangers,
            international: event.international,
          );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (page) => emit(
        state.copyWith(
          settings: settings,
          hits: page.items,
          searching: false,
          searchHint: page.items.isEmpty
              ? (event.international
                    ? 'No encontramos a nadie con esa búsqueda.'
                    : 'No hay coincidencias en tu país. Prueba “Incluir otros países” si la persona está afuera.')
              : null,
          clearHint: page.items.isNotEmpty,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          searching: false,
          searchHint: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onAdd(FriendsAdd event, Emitter<FriendsState> emit) async {
    emit(state.copyWith(busyUserId: event.userId));
    final result = await _repository.addFriend(userId: event.userId);
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(clearBusy: true));
    result.when(
      success: (_) {
        emit(
          state.copyWith(
            notice: 'Solicitud enviada. El chat se abre cuando acepte.',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
        add(FriendsStarted(chatPicker: state.chatPicker));
      },
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onAccept(
    FriendsAccept event,
    Emitter<FriendsState> emit,
  ) async {
    final result = event.needsTutor
        ? await _repository.tutorApprove(event.friendshipId)
        : await _repository.accept(event.friendshipId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) {
        emit(
          state.copyWith(notice: 'Listo', noticeSeq: state.noticeSeq + 1),
        );
        add(FriendsStarted(chatPicker: state.chatPicker));
      },
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onReject(
    FriendsReject event,
    Emitter<FriendsState> emit,
  ) async {
    final result = await _repository.reject(event.friendshipId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) {
        emit(
          state.copyWith(
            notice: 'Solicitud cerrada.',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
        add(FriendsStarted(chatPicker: state.chatPicker));
      },
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onSavePrivacy(
    FriendsSavePrivacy event,
    Emitter<FriendsState> emit,
  ) async {
    final result = await _repository.updateSettings(
      allowStrangerSearch: state.privacyStrangers,
      allowInternationalSearch: state.privacyInternational,
      allowMessagesBeforeAccept: state.settings.allowMessagesBeforeAccept,
      whoCanContact: state.settings.whoCanContact,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(
        state.copyWith(
          settings: value,
          notice: 'Privacidad actualizada.',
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

  Future<void> _onSync(
    FriendsSyncContacts event,
    Emitter<FriendsState> emit,
  ) async {
    final result = await _repository.syncContacts(
      country: CountryRegistration.defaultCountryCode(),
      phones: event.phones,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (sync) => emit(state.copyWith(onCiervo: sync.onCiervo)),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
