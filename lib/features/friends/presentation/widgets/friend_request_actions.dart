import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../notifications/domain/entities/app_notification.dart';
import '../../data/friends_repository.dart';
import '../bloc/friends_bloc.dart';

class FriendRequestActions extends StatelessWidget {
  const FriendRequestActions({required this.item, this.onDone, super.key});

  final AppNotification item;
  final VoidCallback? onDone;

  static bool matches(AppNotification item) {
    final type = (item.type ?? '').toLowerCase();
    return type.contains('friend_request') ||
        type.contains('kid_friend_pending_tutor');
  }

  static int? friendshipId(AppNotification item) {
    final fromResource = int.tryParse(item.resourceId ?? '');
    if (fromResource != null && fromResource > 0) return fromResource;
    final link = item.deepLink ?? '';
    final match = RegExp(r'/friends/requests/(\d+)').firstMatch(link);
    if (match != null) return int.tryParse(match.group(1)!);
    final meta = item.metadataJson ?? '';
    final metaMatch = RegExp(r'"friendshipId"\s*:\s*(\d+)').firstMatch(meta);
    return metaMatch == null ? null : int.tryParse(metaMatch.group(1)!);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FriendsBloc(getIt<FriendsRepository>()),
      child: _FriendRequestActionsView(item: item, onDone: onDone),
    );
  }
}

class _FriendRequestActionsView extends StatelessWidget {
  const _FriendRequestActionsView({required this.item, this.onDone});

  final AppNotification item;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<FriendsBloc, FriendsState>(
      listenWhen: (previous, current) => previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        if (notice == 'Listo' || notice == 'Solicitud cerrada.') {
          onDone?.call();
          return;
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        if (state.notice == 'Listo' || state.notice == 'Solicitud cerrada.') {
          return const Padding(
            padding: EdgeInsets.only(top: AppSpacing.sm),
            child: Text('Listo'),
          );
        }
        final tutor = (item.type ?? '').toLowerCase().contains('tutor');
        final id = FriendRequestActions.friendshipId(item);
        final busy = state.busyUserId != null;
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Expanded(
                child: CiervoButton(
                  label: tutor ? 'Aprobar' : 'Aceptar',
                  onPressed: busy || id == null
                      ? null
                      : () => context.read<FriendsBloc>().add(
                          FriendsAccept(friendshipId: id, needsTutor: tutor),
                        ),
                  dense: true,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: CiervoButton(
                  label: 'Rechazar',
                  variant: CiervoButtonVariant.secondary,
                  onPressed: busy || id == null
                      ? null
                      : () => context.read<FriendsBloc>().add(FriendsReject(id)),
                  dense: true,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
