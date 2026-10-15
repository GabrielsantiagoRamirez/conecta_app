import 'dart:async';

sealed class MembershipEvent {
  final Completer<void> completer = Completer<void>();
}

final class MembershipLoad extends MembershipEvent {}

final class MembershipLoadFresh extends MembershipEvent {
  MembershipLoadFresh({this.force = true});

  final bool force;
}

final class MembershipClear extends MembershipEvent {}

final class MembershipRefreshIfLoaded extends MembershipEvent {}
