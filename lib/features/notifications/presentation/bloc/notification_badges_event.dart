sealed class NotificationBadgesEvent {
  const NotificationBadgesEvent();
}

final class NotificationBadgesRefresh extends NotificationBadgesEvent {
  const NotificationBadgesRefresh({this.force = false});

  final bool force;
}

final class NotificationBadgesSetLocalChatUnread
    extends NotificationBadgesEvent {
  const NotificationBadgesSetLocalChatUnread(this.count);

  final int count;
}

final class NotificationBadgesClear extends NotificationBadgesEvent {
  const NotificationBadgesClear();
}
