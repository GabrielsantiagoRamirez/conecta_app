import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/notification_badges.dart';
import '../../domain/repositories/notifications_repository.dart';
import 'notification_badges_event.dart';

export 'notification_badges_event.dart';

class NotificationBadgesBloc
    extends Bloc<NotificationBadgesEvent, NotificationBadges> {
  NotificationBadgesBloc(this._repository) : super(const NotificationBadges()) {
    on<NotificationBadgesRefresh>(_onRefresh);
    on<NotificationBadgesSetLocalChatUnread>(_onSetLocalChatUnread);
    on<NotificationBadgesClear>(_onClear);
  }

  final NotificationsRepository _repository;
  int _localChatUnread = 0;
  bool _chatFromInbox = false;
  DateTime? _lastRemoteFetchAt;
  Future<void>? _inFlight;

  /// Evita rafagas de GET /badges al cambiar de pestaña.
  static const minRemoteInterval = Duration(seconds: 12);

  Future<void> _onRefresh(
    NotificationBadgesRefresh event,
    Emitter<NotificationBadges> emit,
  ) async {
    if (!event.force &&
        _lastRemoteFetchAt != null &&
        DateTime.now().difference(_lastRemoteFetchAt!) < minRemoteInterval) {
      return;
    }
    final existing = _inFlight;
    if (existing != null) {
      await existing;
      return;
    }

    final future = _fetch(emit);
    _inFlight = future;
    try {
      await future;
    } finally {
      if (identical(_inFlight, future)) _inFlight = null;
    }
  }

  Future<void> _fetch(Emitter<NotificationBadges> emit) async {
    final result = await _repository.badges();
    if (isClosed || emit.isDone) return;
    _lastRemoteFetchAt = DateTime.now();
    result.when(
      success: (remote) => emit(_merge(remote)),
      failure: (_) {
        if (_chatFromInbox || _localChatUnread > 0) emit(_merge(state));
      },
    );
  }

  /// Complementa el badge de Chat con unread del inbox (API de conversaciones).
  /// Tras cargar el inbox, este valor manda sobre el remoto (evita badges fantasma).
  void _onSetLocalChatUnread(
    NotificationBadgesSetLocalChatUnread event,
    Emitter<NotificationBadges> emit,
  ) {
    _localChatUnread = event.count < 0 ? 0 : event.count;
    _chatFromInbox = true;
    emit(_merge(state));
  }

  NotificationBadges _merge(NotificationBadges remote) {
    final chat = _chatFromInbox
        ? _localChatUnread
        : (remote.chat > _localChatUnread ? remote.chat : _localChatUnread);
    final extra = chat - remote.chat;
    final total = remote.total + (extra > 0 ? extra : 0);
    return NotificationBadges(
      total: total,
      wallet: remote.wallet,
      chat: chat,
      delivery: remote.delivery,
      reservations: remote.reservations,
      promos: remote.promos,
      compras: remote.compras,
      seguridad: remote.seguridad,
    );
  }

  /// Reinicia los contadores al cerrar sesión para no mostrar datos ajenos.
  void _onClear(
    NotificationBadgesClear event,
    Emitter<NotificationBadges> emit,
  ) {
    _localChatUnread = 0;
    _chatFromInbox = false;
    _lastRemoteFetchAt = null;
    _inFlight = null;
    emit(const NotificationBadges());
  }
}
