// ignore_for_file: unnecessary_underscores

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/notifications/notifications_sync.dart';
import '../../../../core/notifications/notification_deep_link.dart';
import '../../../../core/permissions/app_permission_state.dart';
import '../../../../core/permissions/permission_kind.dart';
import '../../../../core/permissions/permission_manager.dart';
import '../../../../core/layout/ciervo_page_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../wallet/presentation/widgets/ciervo_digital_card.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../bloc/notifications_bloc.dart';
import '../bloc/notifications_state.dart';
import '../../../friends/presentation/widgets/friend_request_actions.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          NotificationsBloc(getIt<NotificationsRepository>())
            ..add(const NotificationsLoad()),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatefulWidget {
  const _NotificationsView();

  @override
  State<_NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<_NotificationsView> {
  static const _filters = <String?, String>{
    null: 'Todas',
    'pagos': 'Pagos',
    'chat': 'Chat',
    'compras': 'Compras',
    'seguridad': 'Seguridad',
  };

  String? _inboxGroup;
  StreamSubscription<void>? _syncSubscription;

  @override
  void initState() {
    super.initState();
    _syncSubscription = getIt<NotificationsSync>().onRefresh.listen((_) {
      if (!mounted) return;
      context.read<NotificationsBloc>().add(
        NotificationsLoad(inboxGroup: _inboxGroup),
      );
    });
  }

  @override
  void dispose() {
    _syncSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    appBar: AppBar(
      title: const Text('CIERVO CLUB'),
      actions: [
        IconButton(
          tooltip: 'Preferencias',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const NotificationPreferencesPage(),
            ),
          ),
          icon: const Icon(Icons.tune),
        ),
        IconButton(
          tooltip: 'Marcar todas como leidas',
          onPressed: () async {
            final bloc = context.read<NotificationsBloc>();
            final pending = bloc.stream.firstWhere(
              (state) => state.status != NotificationsStatus.actionLoading,
            );
            bloc.add(const NotificationsMarkAllAsRead());
            await pending;
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Notificaciones marcadas como leidas.'),
              ),
            );
          },
          icon: const Icon(Icons.done_all),
        ),
        IconButton(
          tooltip: 'Eliminar todas',
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Eliminar todas'),
                content: const Text('Esta accion no se puede deshacer.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Eliminar'),
                  ),
                ],
              ),
            );
            if (confirm == true && context.mounted) {
              context.read<NotificationsBloc>().add(
                const NotificationsDeleteAll(),
              );
            }
          },
          icon: const Icon(Icons.delete_sweep_outlined),
        ),
      ],
    ),
    body: Column(
      children: [
        const _PushPermissionCard(),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            children: _filters.entries.map((entry) {
              final selected = _inboxGroup == entry.key;
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: FilterChip(
                  label: Text(entry.value),
                  selected: selected,
                  onSelected: (_) {
                    setState(() => _inboxGroup = entry.key);
                    context.read<NotificationsBloc>().add(
                      NotificationsLoad(inboxGroup: entry.key),
                    );
                  },
                  selectedColor: Theme.of(context).colorScheme.primaryContainer,
                  checkmarkColor: Theme.of(context).colorScheme.primary,
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: BlocBuilder<NotificationsBloc, NotificationsState>(
            builder: (context, state) {
              return RefreshIndicator(
                color: Theme.of(context).colorScheme.primary,
                onRefresh: () async {
                  final bloc = context.read<NotificationsBloc>();
                  final pending = bloc.stream.firstWhere(
                    (next) =>
                        next.status == NotificationsStatus.loaded ||
                        next.status == NotificationsStatus.empty ||
                        next.status == NotificationsStatus.failure,
                  );
                  bloc.add(NotificationsLoad(inboxGroup: _inboxGroup));
                  await pending;
                },
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: switch (state.status) {
                    NotificationsStatus.initial ||
                    NotificationsStatus.loading => const CiervoLoadingState(),
                    NotificationsStatus.empty => const CiervoEmptyState(
                      title: 'Sin notificaciones',
                      description:
                          'Aqui veras avisos de pagos, chat, compras, seguridad y viajes.',
                      icon: Icons.notifications_none,
                    ),
                    NotificationsStatus.failure => CiervoErrorState(
                      title: 'No pudimos cargar notificaciones',
                      description: state.errorMessage ?? 'Intenta nuevamente.',
                      onRetry: () => context.read<NotificationsBloc>().add(
                        NotificationsLoad(inboxGroup: _inboxGroup),
                      ),
                    ),
                    _ => ListView.separated(
                      itemCount: state.items.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final item = state.items[index];
                        return Dismissible(
                          key: ValueKey(item.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: CiervoBrandColors.expense,
                            child: const Icon(Icons.delete_outline),
                          ),
                          onDismissed: (_) => context
                              .read<NotificationsBloc>()
                              .add(NotificationsDeleteNotification(item.id)),
                          child: InkWell(
                            onTap: () => _openNotification(context, item),
                            child: CiervoCard(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Image.asset(
                                    'assets/notifications/ciervo_logo_gold.png',
                                    width: 40,
                                    height: 40,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.title,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      fontWeight: item.isRead
                                                          ? FontWeight.w500
                                                          : FontWeight.w700,
                                                      color: item.isRead
                                                          ? Theme.of(context)
                                                                .colorScheme
                                                                .onSurfaceVariant
                                                          : Theme.of(context)
                                                                .colorScheme
                                                                .onSurface,
                                                    ),
                                              ),
                                            ),
                                            if (!item.isRead)
                                              Container(
                                                width: 8,
                                                height: 8,
                                                margin: const EdgeInsets.only(
                                                  left: AppSpacing.xs,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                          ],
                                        ),
                                        if ((item.category ?? item.type)
                                                ?.isNotEmpty ==
                                            true) ...[
                                          const SizedBox(
                                            height: AppSpacing.xxs,
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: CiervoBrandColors.gold
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              DisplayLabels.inboxGroup(
                                                item.inboxGroup ??
                                                    item.category ??
                                                    item.type!,
                                              ),
                                              style: TextStyle(
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.primary,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: AppSpacing.xxs),
                                        Text(
                                          item.message,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                            height: 1.35,
                                          ),
                                        ),
                                        if ((item.actionLabel ?? '')
                                            .isNotEmpty) ...[
                                          const SizedBox(
                                            height: AppSpacing.xxs,
                                          ),
                                          Text(
                                            item.actionLabel!,
                                            style: TextStyle(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                        if (item.date != null) ...[
                                          const SizedBox(
                                            height: AppSpacing.xxs,
                                          ),
                                          Text(
                                            _formatNotificationDate(item.date!),
                                            style: TextStyle(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                        if (FriendRequestActions.matches(item))
                                          FriendRequestActions(item: item),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  },
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _PushPermissionCard extends StatefulWidget {
  const _PushPermissionCard();

  @override
  State<_PushPermissionCard> createState() => _PushPermissionCardState();
}

class _PushPermissionCardState extends State<_PushPermissionCard> {
  AppPermissionState? _state;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final state = await PermissionManager.instance.status(
      AppPermissionKind.notifications,
    );
    if (mounted) setState(() => _state = state);
  }

  Future<void> _enable() async {
    await PermissionManager.instance.ensure(
      context,
      AppPermissionKind.notifications,
    );
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null || state.allowsUse) return const SizedBox.shrink();
    return MaterialBanner(
      content: Text(
        state.needsSettings
            ? 'Las notificaciones están bloqueadas en el sistema.'
            : 'Activa las notificaciones para recibir alertas de pagos, seguridad y Movie.',
      ),
      leading: const Icon(Icons.notifications_off_outlined),
      actions: [
        TextButton(
          onPressed: state.needsSettings
              ? () async {
                  await PermissionManager.instance.openSettings();
                  await _refresh();
                }
              : _enable,
          child: Text(state.needsSettings ? 'Abrir ajustes' : 'Activar'),
        ),
      ],
    );
  }
}

String _formatNotificationDate(DateTime date) {
  final local = date.toLocal();
  final diff = DateTime.now().difference(local);
  if (diff.inMinutes < 1) return 'Ahora';
  if (diff.inHours < 1) return 'Hace ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'Hace ${diff.inHours} h';
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month/${local.year} $hour:$minute';
}

Future<void> _openNotification(
  BuildContext context,
  AppNotification item,
) async {
  if (!item.isRead) {
    context.read<NotificationsBloc>().add(NotificationsMarkAsRead(item.id));
  }
  final handled = NotificationDeepLink.open(context, item);
  if (!handled && context.mounted) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _NotificationDetailPage(item: item),
      ),
    );
  }
}

class _NotificationDetailPage extends StatelessWidget {
  const _NotificationDetailPage({required this.item});

  final AppNotification item;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: CiervoBrandColors.background,
    appBar: AppBar(
      backgroundColor: CiervoBrandColors.background,
      foregroundColor: CiervoBrandColors.gold,
      title: const Text('Detalle'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        CiervoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/notifications/ciervo_logo_gold.png',
                    width: 44,
                    height: 44,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      item.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                item.message,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(height: 1.4),
              ),
              if (item.date != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  _formatNotificationDate(item.date!),
                  style: const TextStyle(color: CiervoBrandColors.textMuted),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              _detail('Tipo', item.type),
              _detail('Categoría', item.category),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _detail(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text('$label: $value'),
    );
  }
}

class NotificationPreferencesPage extends StatelessWidget {
  const NotificationPreferencesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          NotificationsBloc(getIt<NotificationsRepository>())
            ..add(const NotificationsLoadPreferences()),
      child: const _NotificationPreferencesView(),
    );
  }
}

class _NotificationPreferencesView extends StatelessWidget {
  const _NotificationPreferencesView();

  @override
  Widget build(BuildContext context) {
    return BlocListener<NotificationsBloc, NotificationsState>(
      listenWhen: (previous, next) =>
          previous.preferencesNoticeSeq != next.preferencesNoticeSeq,
      listener: (context, state) {
        final notice = state.preferencesNotice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Preferencias')),
        body: BlocBuilder<NotificationsBloc, NotificationsState>(
          builder: (context, state) {
            if (state.preferencesLoading) return const CiervoLoadingState();
            if (state.preferencesError != null) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: CiervoErrorState(
                  title: 'No pudimos cargar preferencias',
                  description: state.preferencesError!,
                  onRetry: () => context.read<NotificationsBloc>().add(
                    const NotificationsLoadPreferences(),
                  ),
                ),
              );
            }
            if (state.channels.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: CiervoEmptyState(
                  title: 'Sin preferencias disponibles',
                  description:
                      'Aún no hay canales de notificación configurados para tu cuenta.',
                  icon: Icons.tune,
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              itemCount: state.channels.length + 1,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: CiervoPageLayout.cardGap),
              itemBuilder: (context, index) {
                if (index == state.channels.length) {
                  return FilledButton.icon(
                    onPressed: state.preferencesSaving
                        ? null
                        : () => context.read<NotificationsBloc>().add(
                            const NotificationsSavePreferences(),
                          ),
                    icon: const Icon(Icons.save_outlined),
                    label: Text(
                      state.preferencesSaving
                          ? 'Guardando…'
                          : 'Guardar preferencias',
                    ),
                  );
                }
                final channel = state.channels[index];
                return CiervoCard(
                  padding: CiervoPageLayout.compactCardPadding,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(channel.name),
                    subtitle: channel.description == null
                        ? null
                        : Text(channel.description!),
                    value: channel.enabled,
                    onChanged: channel.configurable
                        ? (value) => context.read<NotificationsBloc>().add(
                            NotificationsSetChannelEnabled(
                              code: channel.code,
                              enabled: value,
                            ),
                          )
                        : null,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
