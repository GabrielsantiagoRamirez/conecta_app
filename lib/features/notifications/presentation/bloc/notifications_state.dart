import '../../domain/entities/app_notification.dart';

enum NotificationsStatus {
  initial,
  loading,
  loaded,
  empty,
  failure,
  actionLoading,
}

class NotificationChannelPref {
  const NotificationChannelPref({
    required this.code,
    required this.name,
    required this.enabled,
    this.description,
    this.configurable = true,
  });

  final String code;
  final String name;
  final bool enabled;
  final String? description;
  final bool configurable;

  NotificationChannelPref copyWith({bool? enabled}) => NotificationChannelPref(
    code: code,
    name: name,
    enabled: enabled ?? this.enabled,
    description: description,
    configurable: configurable,
  );
}

class NotificationsState {
  const NotificationsState({
    this.status = NotificationsStatus.initial,
    this.items = const [],
    this.errorMessage,
    this.selectedInboxGroup,
    this.channels = const [],
    this.preferencesLoading = false,
    this.preferencesSaving = false,
    this.preferencesError,
    this.preferencesNotice,
    this.preferencesNoticeSeq = 0,
  });

  final NotificationsStatus status;
  final List<AppNotification> items;
  final String? errorMessage;
  final String? selectedInboxGroup;
  final List<NotificationChannelPref> channels;
  final bool preferencesLoading;
  final bool preferencesSaving;
  final String? preferencesError;
  final String? preferencesNotice;
  final int preferencesNoticeSeq;

  NotificationsState copyWith({
    NotificationsStatus? status,
    List<AppNotification>? items,
    String? errorMessage,
    bool clearError = false,
    String? selectedInboxGroup,
    bool clearInboxGroup = false,
    List<NotificationChannelPref>? channels,
    bool? preferencesLoading,
    bool? preferencesSaving,
    String? preferencesError,
    bool clearPreferencesError = false,
    String? preferencesNotice,
    int? preferencesNoticeSeq,
  }) => NotificationsState(
    status: status ?? this.status,
    items: items ?? this.items,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    selectedInboxGroup: clearInboxGroup
        ? null
        : selectedInboxGroup ?? this.selectedInboxGroup,
    channels: channels ?? this.channels,
    preferencesLoading: preferencesLoading ?? this.preferencesLoading,
    preferencesSaving: preferencesSaving ?? this.preferencesSaving,
    preferencesError: clearPreferencesError
        ? null
        : preferencesError ?? this.preferencesError,
    preferencesNotice: preferencesNotice ?? this.preferencesNotice,
    preferencesNoticeSeq: preferencesNoticeSeq ?? this.preferencesNoticeSeq,
  );
}
