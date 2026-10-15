import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../domain/repositories/safety_repository.dart';
import '../bloc/safety_bloc.dart';

class BlockedUsersPage extends StatelessWidget {
  const BlockedUsersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SafetyBloc(getIt<SafetyRepository>())
        ..add(const SafetyBlockedStarted()),
      child: const _BlockedUsersView(),
    );
  }
}

class _BlockedUsersView extends StatelessWidget {
  const _BlockedUsersView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SafetyBloc, SafetyState>(
      listenWhen: (previous, current) => previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final loading =
            state.status == SafetyStatus.initial ||
            state.status == SafetyStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Usuarios bloqueados')),
          body: loading
              ? const Center(child: CircularProgressIndicator())
              : state.errorMessage != null
              ? CiervoErrorState(
                  title: 'No pudimos cargar',
                  description: state.errorMessage!,
                  onRetry: () => context.read<SafetyBloc>().add(
                    const SafetyBlockedStarted(),
                  ),
                )
              : state.users.isEmpty
              ? const CiervoEmptyState(
                  icon: Icons.people_outline,
                  title: 'Sin bloqueos',
                  description: 'No tienes usuarios bloqueados.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: state.users.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final user = state.users[index];
                    return CiervoCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundImage: user.photoUrl != null
                              ? NetworkImage(user.photoUrl!)
                              : null,
                          child: user.photoUrl == null
                              ? const Icon(Icons.person_outline)
                              : null,
                        ),
                        title: Text(user.displayName ?? 'Usuario CIERVO'),
                        subtitle: user.ciervoUserCode != null
                            ? Text('CIERVO ID: ${user.ciervoUserCode}')
                            : null,
                        trailing: TextButton(
                          onPressed: () => context.read<SafetyBloc>().add(
                            SafetyUnblock(user.userId),
                          ),
                          child: const Text('Desbloquear'),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
