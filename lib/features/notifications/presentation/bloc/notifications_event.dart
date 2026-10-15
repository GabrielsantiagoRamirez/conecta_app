sealed class NotificationsEvent {
  const NotificationsEvent();
}

final class NotificationsLoad extends NotificationsEvent {
  const NotificationsLoad({this.inboxGroup});

  final String? inboxGroup;
}

final class NotificationsMarkAsRead extends NotificationsEvent {
  const NotificationsMarkAsRead(this.id);

  final String id;
}

final class NotificationsMarkAllAsRead extends NotificationsEvent {
  const NotificationsMarkAllAsRead();
}

final class NotificationsDeleteNotification extends NotificationsEvent {
  const NotificationsDeleteNotification(this.id);

  final String id;
}

final class NotificationsDeleteAll extends NotificationsEvent {
  const NotificationsDeleteAll();
}

final class NotificationsLoadPreferences extends NotificationsEvent {
  const NotificationsLoadPreferences();
}

final class NotificationsSetChannelEnabled extends NotificationsEvent {
  const NotificationsSetChannelEnabled({
    required this.code,
    required this.enabled,
  });

  final String code;
  final bool enabled;
}

final class NotificationsSavePreferences extends NotificationsEvent {
  const NotificationsSavePreferences();
}
