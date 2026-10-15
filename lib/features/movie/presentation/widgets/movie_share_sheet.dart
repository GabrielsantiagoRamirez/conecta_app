import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../domain/models/movie_models.dart';
import '../bloc/movie_share_bloc.dart';

Future<bool?> showMovieShareSheet({
  required BuildContext context,
  required MovieSummary movie,
}) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => BlocProvider(
    create: (_) =>
        MovieShareBloc(getIt<ChatRepository>())..add(const MovieShareStarted()),
    child: _MovieShareSheet(movie: movie),
  ),
);

class _MovieShareSheet extends StatefulWidget {
  const _MovieShareSheet({required this.movie});

  final MovieSummary movie;

  @override
  State<_MovieShareSheet> createState() => _MovieShareSheetState();
}

class _MovieShareSheetState extends State<_MovieShareSheet> {
  final _message = TextEditingController();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<MovieShareBloc, MovieShareState>(
    listenWhen: (previous, current) => !previous.shared && current.shared,
    listener: (context, state) => Navigator.of(context).pop(true),
    builder: (context, state) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .68,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Compartir “${widget.movie.title}”',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _message,
                maxLength: 500,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Mensaje (opcional)',
                  hintText: 'Agrega un comentario',
                ),
              ),
              if (state.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    state.errorMessage!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              Expanded(child: _body(state)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _body(MovieShareState state) {
    if (state.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.errorMessage != null && state.conversations.isEmpty) {
      return Center(
        child: OutlinedButton.icon(
          onPressed: () => context.read<MovieShareBloc>().add(
            const MovieShareStarted(),
          ),
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      );
    }
    if (state.conversations.isEmpty) {
      return const Center(
        child: Text(
          'No tienes conversaciones abiertas disponibles.',
          textAlign: TextAlign.center,
        ),
      );
    }
    return ListView.separated(
      itemCount: state.conversations.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final conversation = state.conversations[index];
        final sharing = state.sharingId == conversation.id;
        return ListTile(
          leading: const CircleAvatar(child: Icon(Icons.chat_outlined)),
          title: Text(conversation.title),
          subtitle: Text(_conversationTypeLabel(conversation.type)),
          trailing: sharing
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send_outlined),
          enabled: state.sharingId == null,
          onTap: () => context.read<MovieShareBloc>().add(
            MovieShareSubmit(
              movieId: widget.movie.id,
              conversationId: conversation.id,
              message: _message.text,
            ),
          ),
        );
      },
    );
  }
}

String _conversationTypeLabel(String type) => switch (type.toLowerCase()) {
  'direct' => 'Conversación privada',
  'business' => 'Negocio',
  'family' => 'Familia',
  'support' => 'Soporte',
  _ => 'Conversación',
};
