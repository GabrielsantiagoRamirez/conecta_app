import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/utils/display_labels.dart';
import '../../domain/repositories/notifications_repository.dart';
import 'notifications_event.dart';
import 'notifications_state.dart';

export 'notifications_event.dart';

class NotificationsBloc extends Bloc<NotificationsEvent, NotificationsState> {
  NotificationsBloc(this._repository) : super(const NotificationsState()) {
    on<NotificationsLoad>(_onLoad, transformer: restartable());
    on<NotificationsMarkAsRead>(_onMarkAsRead, transformer: droppable());
    on<NotificationsMarkAllAsRead>(_onMarkAllAsRead, transformer: droppable());
    on<NotificationsDeleteNotification>(
      _onDeleteNotification,
      transformer: droppable(),
    );
    on<NotificationsDeleteAll>(_onDeleteAll, transformer: droppable());
    on<NotificationsLoadPreferences>(_onLoadPreferences);
    on<NotificationsSetChannelEnabled>(_onSetChannel);
    on<NotificationsSavePreferences>(
      _onSavePreferences,
      transformer: droppable(),
    );
  }

  final NotificationsRepository _repository;

  Future<void> _onLoad(
    NotificationsLoad event,
    Emitter<NotificationsState> emit,
  ) {
    return _load(event.inboxGroup, emit);
  }

  Future<void> _load(
    String? inboxGroup,
    Emitter<NotificationsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: NotificationsStatus.loading,
        items: const [],
        selectedInboxGroup: inboxGroup,
        clearInboxGroup: inboxGroup == null,
      ),
    );
    final result = await _repository.notifications(inboxGroup: inboxGroup);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: items.isEmpty
              ? NotificationsStatus.empty
              : NotificationsStatus.loaded,
          items: items,
          clearError: true,
          selectedInboxGroup: inboxGroup,
          clearInboxGroup: inboxGroup == null,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: NotificationsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          items: state.items,
          selectedInboxGroup: inboxGroup,
          clearInboxGroup: inboxGroup == null,
        ),
      ),
    );
  }

  Future<void> _onMarkAsRead(
    NotificationsMarkAsRead event,
    Emitter<NotificationsState> emit,
  ) async {
    await _repository.notification(event.id, markRead: true);
    if (isClosed || emit.isDone) return;
    await _load(state.selectedInboxGroup, emit);
  }

  Future<void> _onMarkAllAsRead(
    NotificationsMarkAllAsRead event,
    Emitter<NotificationsState> emit,
  ) async {
    emit(state.copyWith(status: NotificationsStatus.actionLoading));
    final result = await _repository.markAllAsRead();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) =>
          add(NotificationsLoad(inboxGroup: state.selectedInboxGroup)),
      failure: (error) => emit(
        state.copyWith(
          status: NotificationsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onDeleteNotification(
    NotificationsDeleteNotification event,
    Emitter<NotificationsState> emit,
  ) async {
    final result = await _repository.deleteNotification(event.id);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) =>
          add(NotificationsLoad(inboxGroup: state.selectedInboxGroup)),
      failure: (error) => emit(
        state.copyWith(
          status: NotificationsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onDeleteAll(
    NotificationsDeleteAll event,
    Emitter<NotificationsState> emit,
  ) async {
    final result = await _repository.deleteAllNotifications();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) =>
          add(NotificationsLoad(inboxGroup: state.selectedInboxGroup)),
      failure: (error) => emit(
        state.copyWith(
          status: NotificationsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onLoadPreferences(
    NotificationsLoadPreferences event,
    Emitter<NotificationsState> emit,
  ) async {
    emit(
      state.copyWith(preferencesLoading: true, clearPreferencesError: true),
    );
    final result = await _repository.preferences();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(
        state.copyWith(
          preferencesLoading: false,
          channels: _parseChannels(value),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          preferencesLoading: false,
          preferencesError: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _onSetChannel(
    NotificationsSetChannelEnabled event,
    Emitter<NotificationsState> emit,
  ) {
    emit(
      state.copyWith(
        channels: [
          for (final channel in state.channels)
            if (channel.code == event.code && channel.configurable)
              channel.copyWith(enabled: event.enabled)
            else
              channel,
        ],
      ),
    );
  }

  Future<void> _onSavePreferences(
    NotificationsSavePreferences event,
    Emitter<NotificationsState> emit,
  ) async {
    emit(state.copyWith(preferencesSaving: true));
    final payload = {
      'channels': state.channels
          .map((channel) => {'code': channel.code, 'enabled': channel.enabled})
          .toList(),
    };
    final result = await _repository.updatePreferences(payload);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          preferencesSaving: false,
          preferencesNotice: 'Preferencias actualizadas.',
          preferencesNoticeSeq: state.preferencesNoticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          preferencesSaving: false,
          preferencesNotice: UserErrorMessage.from(error),
          preferencesNoticeSeq: state.preferencesNoticeSeq + 1,
        ),
      ),
    );
  }

  List<NotificationChannelPref> _parseChannels(Map<String, dynamic> source) {
    final raw = source['channels'];
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .map(
            (item) => NotificationChannelPref(
              code: '${item['code'] ?? ''}',
              name: '${item['name'] ?? item['code'] ?? 'Canal'}',
              enabled: item['enabled'] == true,
              description: item['description']?.toString(),
              configurable: item['configurable'] != false,
            ),
          )
          .where((channel) => channel.code.isNotEmpty)
          .toList();
    }
    final result = <NotificationChannelPref>[];
    for (final entry in source.entries) {
      final value = entry.value;
      if (value is! bool) continue;
      result.add(
        NotificationChannelPref(
          code: entry.key,
          name: DisplayLabels.notificationPreference(entry.key),
          enabled: value,
        ),
      );
    }
    return result;
  }
}
