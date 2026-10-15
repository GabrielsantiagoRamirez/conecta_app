import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../kids/data/dtos/child_profile_dto.dart';
import '../../data/family_chat_repository.dart';
import '../../domain/entities/family_member.dart';
import '../bloc/family_chat_bloc.dart';
import 'family_conversation_page.dart';

class FamilyChatPage extends StatelessWidget {
  const FamilyChatPage({this.childId, super.key});
  final String? childId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FamilyChatBloc(getIt<FamilyChatRepository>())
        ..add(const FamilyChatStarted()),
      child: _FamilyChatView(childId: childId),
    );
  }
}

class _FamilyChatView extends StatelessWidget {
  const _FamilyChatView({required this.childId});

  final String? childId;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<FamilyChatBloc, FamilyChatState>(
      listenWhen: (previous, current) =>
          previous.noticeSeq != current.noticeSeq ||
          previous.pickerSeq != current.pickerSeq ||
          previous.created != current.created,
      listener: (context, state) async {
        final created = state.created;
        if (created != null) {
          context.read<FamilyChatBloc>().add(const FamilyChatClearCreated());
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => FamilyConversationPage(conversation: created),
            ),
          );
          if (!context.mounted) return;
          context.read<FamilyChatBloc>().add(const FamilyChatStarted());
          return;
        }
        if (state.pickerReady) {
          final selection = await showModalBottomSheet<_FamilyChatSelection>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (context) => _FamilyChatPickerSheet(
              members: state.members,
              children: state.children,
              initialChildId: childId,
            ),
          );
          if (!context.mounted) return;
          context.read<FamilyChatBloc>().add(const FamilyChatClearCreated());
          if (selection == null) return;
          context.read<FamilyChatBloc>().add(
            FamilyChatCreate(
              childId: selection.childId,
              participantUserId: selection.member.userId,
            ),
          );
          return;
        }
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final loading =
            state.status == FamilyChatStatus.initial ||
            state.status == FamilyChatStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Chat familiar')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => context.read<FamilyChatBloc>().add(
              const FamilyChatLoadPicker(),
            ),
            icon: const Icon(Icons.add_comment_outlined),
            label: const Text('Nueva conversación'),
          ),
          body: RefreshIndicator(
            onRefresh: () async => context.read<FamilyChatBloc>().add(
              const FamilyChatStarted(),
            ),
            child: loading
                ? ListView(children: const [CiervoLoadingState(itemCount: 4)])
                : state.errorMessage != null
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      CiervoErrorState(
                        title: 'No pudimos cargar el chat familiar',
                        description: state.errorMessage!,
                        onRetry: () => context.read<FamilyChatBloc>().add(
                          const FamilyChatStarted(),
                        ),
                      ),
                    ],
                  )
                : state.items.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: const [
                      CiervoEmptyState(
                        title: 'Sin conversaciones familiares',
                        description:
                            'Inicia una conversación entre tutores para coordinar el cuidado de tus menores.',
                        icon: Icons.family_restroom,
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: state.items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = state.items[index];
                      final hasUnread = item.unreadCount > 0;
                      final preview =
                          item.lastMessage?.trim() ??
                          'Conversación entre tutores';
                      return ListTile(
                        tileColor: hasUnread
                            ? Theme.of(context)
                                  .colorScheme
                                  .primaryContainer
                                  .withValues(alpha: 0.12)
                            : null,
                        leading: const CircleAvatar(
                          child: Icon(Icons.family_restroom),
                        ),
                        title: Text(
                          item.title,
                          style: hasUnread
                              ? Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700)
                              : null,
                        ),
                        subtitle: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: hasUnread
                              ? Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w600)
                              : null,
                        ),
                        trailing: item.unreadCount > 0
                            ? Badge(label: Text('${item.unreadCount}'))
                            : const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  FamilyConversationPage(conversation: item),
                            ),
                          );
                          if (!context.mounted) return;
                          context.read<FamilyChatBloc>().add(
                            const FamilyChatStarted(),
                          );
                        },
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

class _FamilyChatSelection {
  const _FamilyChatSelection({required this.childId, required this.member});

  final String childId;
  final FamilyMember member;
}

class _FamilyChatPickerSheet extends StatefulWidget {
  const _FamilyChatPickerSheet({
    required this.members,
    required this.children,
    this.initialChildId,
  });

  final List<FamilyMember> members;
  final List<ChildProfileDto> children;
  final String? initialChildId;

  @override
  State<_FamilyChatPickerSheet> createState() => _FamilyChatPickerSheetState();
}

class _FamilyChatPickerSheetState extends State<_FamilyChatPickerSheet> {
  String? _childId;
  FamilyMember? _member;

  @override
  void initState() {
    super.initState();
    _childId =
        widget.initialChildId ??
        (widget.children.length == 1 ? widget.children.first.id : null);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg + bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Nueva conversación familiar',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (widget.children.isNotEmpty) ...[
            Text('Menor', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            ...widget.children.map(
              (child) => RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: child.id,
                groupValue: _childId,
                title: Text('${child.firstName} ${child.lastName}'.trim()),
                onChanged: (value) => setState(() => _childId = value),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ] else
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.md),
              child: Text(
                'No tienes menores vinculados. La conversación se creará sin menor asociado.',
              ),
            ),
          Text('Familiar', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          ...widget.members.map(
            (member) => RadioListTile<FamilyMember>(
              contentPadding: EdgeInsets.zero,
              value: member,
              groupValue: _member,
              title: Text(member.fullName),
              subtitle: Text(
                [
                  if (member.city != null) member.city!,
                  if (member.country != null) member.country!,
                ].join(' · '),
              ),
              onChanged: (value) => setState(() => _member = value),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _member == null
                ? null
                : () => Navigator.pop(
                    context,
                    _FamilyChatSelection(
                      childId: _childId ?? '',
                      member: _member!,
                    ),
                  ),
            child: const Text('Iniciar conversación'),
          ),
        ],
      ),
    );
  }
}
