import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/entities/transfer_directory_entry.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../bloc/transfer_directory_bloc.dart';
import 'ciervo_digital_card.dart';

Future<TransferDirectoryEntry?> showTransferDirectoryListSheet(
  BuildContext context, {
  required String title,
  required TransferDirectorySource source,
  bool showFavoriteToggle = false,
}) {
  return showModalBottomSheet<TransferDirectoryEntry>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => BlocProvider(
      create: (_) =>
          TransferDirectoryBloc(getIt<WalletRepository>())
            ..add(TransferDirectoryLoad(source)),
      child: _TransferDirectoryListSheet(
        title: title,
        source: source,
        showFavoriteToggle: showFavoriteToggle,
      ),
    ),
  );
}

class _TransferDirectoryListSheet extends StatelessWidget {
  const _TransferDirectoryListSheet({
    required this.title,
    required this.source,
    required this.showFavoriteToggle,
  });

  final String title;
  final TransferDirectorySource source;
  final bool showFavoriteToggle;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.72;
    return BlocConsumer<TransferDirectoryBloc, TransferDirectoryState>(
      listenWhen: (previous, current) => previous.signal != current.signal,
      listener: (context, state) {
        final message = state.errorMessage;
        if (message == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      },
      builder: (context, state) {
        return SafeArea(
          child: SizedBox(
            height: height,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Expanded(child: _body(context, state)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, TransferDirectoryState state) {
    if (state.isLoading || state.status == TransferDirectoryStatus.idle) {
      return const CiervoLoadingState(itemCount: 4);
    }
    if (state.status == TransferDirectoryStatus.failure) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: CiervoEmptyState(
          title: 'No pudimos cargar la lista',
          description: state.errorMessage ?? 'Intenta de nuevo.',
          icon: Icons.error_outline,
        ),
      );
    }
    final items = state.items;
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: CiervoEmptyState(
          title: 'Sin resultados',
          description:
              'Cuando tengas transferencias o contactos Trans Conecta, aparecerán aquí.',
          icon: Icons.people_outline,
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () async {
        final bloc = context.read<TransferDirectoryBloc>();
        final done = bloc.stream.firstWhere(
          (next) =>
              next.status == TransferDirectoryStatus.loaded ||
              next.status == TransferDirectoryStatus.failure,
        );
        bloc.add(TransferDirectoryLoad(source));
        await done;
      },
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 4),
        itemBuilder: (context, index) {
          final entry = items[index];
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xxs,
            ),
            leading: CircleAvatar(
              backgroundColor: CiervoBrandColors.gold.withValues(alpha: 0.15),
              backgroundImage:
                  entry.photoUrl != null && entry.photoUrl!.isNotEmpty
                  ? NetworkImage(entry.photoUrl!)
                  : null,
              child: entry.photoUrl == null || entry.photoUrl!.isEmpty
                  ? Text(
                      entry.displayName.isNotEmpty
                          ? entry.displayName[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        color: CiervoBrandColors.gold,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
            ),
            title: Text(
              entry.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                entry.subtitle,
                if (entry.lastTransferLabel != null) entry.lastTransferLabel!,
              ].where((line) => line.trim().isNotEmpty).join('\n'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: showFavoriteToggle
                ? IconButton(
                    tooltip: entry.isFavorite
                        ? 'Quitar de favoritos'
                        : 'Agregar a favoritos',
                    onPressed: () => context.read<TransferDirectoryBloc>().add(
                      TransferDirectoryToggle(
                        isFavorite: entry.isFavorite,
                        removeUserId: entry.userId,
                        addUserId: entry.userId.isNotEmpty
                            ? entry.userId
                            : null,
                        ciervoUserCode: entry.ciervoUserCode,
                        username: entry.username,
                        reloadSource: source,
                      ),
                    ),
                    icon: Icon(
                      entry.isFavorite ? Icons.star : Icons.star_outline,
                      color: CiervoBrandColors.gold,
                    ),
                  )
                : entry.isFavorite
                ? const Icon(
                    Icons.star,
                    color: CiervoBrandColors.gold,
                    size: 20,
                  )
                : const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pop(entry),
          );
        },
      ),
    );
  }
}
