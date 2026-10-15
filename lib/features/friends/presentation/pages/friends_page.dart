import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/permissions/permission_kind.dart';
import '../../../../core/permissions/permission_manager.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../identity/presentation/identity_contact.dart';
import '../../../wallet/presentation/widgets/ciervo_digital_card.dart';
import '../../data/friends_models.dart';
import '../../data/friends_repository.dart';
import '../bloc/friends_bloc.dart';

class FriendsPage extends StatelessWidget {
  const FriendsPage({
    this.pickForChat = false,
    this.returnSelection = false,
    this.highlightFriendshipId,
    super.key,
  });

  final bool pickForChat;
  final bool returnSelection;
  final int? highlightFriendshipId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          FriendsBloc(getIt<FriendsRepository>())
            ..add(FriendsStarted(chatPicker: pickForChat)),
      child: _FriendsView(
        pickForChat: pickForChat,
        returnSelection: returnSelection,
        highlightFriendshipId: highlightFriendshipId,
      ),
    );
  }
}

class _FriendsView extends StatefulWidget {
  const _FriendsView({
    required this.pickForChat,
    required this.returnSelection,
    required this.highlightFriendshipId,
  });

  final bool pickForChat;
  final bool returnSelection;
  final int? highlightFriendshipId;

  @override
  State<_FriendsView> createState() => _FriendsViewState();
}

class _FriendsViewState extends State<_FriendsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _search = TextEditingController();
  String? _openingChatId;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: widget.pickForChat ? 1 : 4,
      vsync: this,
      initialIndex: widget.highlightFriendshipId != null && !widget.pickForChat
          ? 1
          : 0,
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() {
    final bloc = context.read<FriendsBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status != FriendsStatus.loading &&
          state.status != FriendsStatus.initial,
    );
    bloc.add(
      FriendsStarted(query: _search.text, chatPicker: widget.pickForChat),
    );
    return done;
  }

  void _runSearch() {
    final bloc = context.read<FriendsBloc>();
    final state = bloc.state;
    bloc.add(
      FriendsSearch(
        query: _search.text,
        chatPicker: widget.pickForChat,
        allowStrangers: state.searchAllowStrangers,
        international: state.searchInternational,
      ),
    );
  }

  Future<void> _openMessage(FriendProfile profile) async {
    if (widget.returnSelection) {
      Navigator.of(context).pop(profile);
      return;
    }
    if (!profile.canMessage) {
      if (profile.friendshipStatus.contains('rejected')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No aceptó tu solicitud de amistad. No podrán hablar hasta que acepte.',
            ),
          ),
        );
        return;
      }
      if (profile.friendshipStatus.contains('pending')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Espera a que acepte la solicitud. Hasta entonces no pueden chatear.',
            ),
          ),
        );
        return;
      }
      if (profile.canAddFriend) {
        context.read<FriendsBloc>().add(FriendsAdd(profile.userId));
      }
      return;
    }
    setState(() => _openingChatId = profile.userId);
    await startCiervoDirectChat(
      context,
      peerUserId: profile.userId,
      title: profile.displayName,
    );
    if (!mounted) return;
    setState(() => _openingChatId = null);
  }

  Future<void> _syncContacts() async {
    final granted = await PermissionManager.instance.ensure(
      context,
      AppPermissionKind.contacts,
    );
    if (!granted || !mounted) return;
    final contacts = await FlutterContacts.getContacts(
      withProperties: true,
      withPhoto: false,
    );
    if (!mounted) return;
    final phones = <Map<String, String>>[];
    for (final contact in contacts.take(400)) {
      for (final phone in contact.phones) {
        final number = phone.number.trim();
        if (number.isEmpty) continue;
        phones.add({'name': contact.displayName, 'phone': number});
      }
    }
    context.read<FriendsBloc>().add(FriendsSyncContacts(phones));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<FriendsBloc, FriendsState>(
      listenWhen: (previous, current) =>
          previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final waiting =
            state.status == FriendsStatus.initial ||
            state.status == FriendsStatus.loading;
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.pickForChat ? 'Elegir amigo' : 'Amigos'),
            bottom: widget.pickForChat
                ? null
                : TabBar(
                    controller: _tabs,
                    isScrollable: true,
                    tabs: const [
                      Tab(text: 'Amigos'),
                      Tab(text: 'Solicitudes'),
                      Tab(text: 'Buscar'),
                      Tab(text: 'Privacidad'),
                    ],
                  ),
          ),
          body: waiting && state.friends.isEmpty && state.requests.isEmpty
              ? const CiervoLoadingState(message: 'Cargando amigos')
              : widget.pickForChat
              ? _friendsPane(state)
              : TabBarView(
                  controller: _tabs,
                  children: [
                    _friendsPane(state),
                    _requestsPane(state),
                    _searchPane(state),
                    _privacyPane(state),
                  ],
                ),
        );
      },
    );
  }

  Widget _friendsPane(FriendsState state) {
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          if (state.errorMessage != null)
            CiervoErrorState(
              title: 'No pudimos cargar amigos',
              description: state.errorMessage!,
              onRetry: () {
                _reload();
              },
            ),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => widget.pickForChat ? _reload() : _runSearch(),
            decoration: const InputDecoration(
              hintText: 'Buscar por nombre o @usuario',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (state.friends.isEmpty)
            const CiervoEmptyState(
              title: 'Aún no tienes amigos',
              description:
                  'Busca un perfil, pide amistad y espera que acepte. El chat 1:1 es solo entre amigos.',
              icon: Icons.people_outline,
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: state.friends.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 0.78,
              ),
              itemBuilder: (context, index) => _FriendCard(
                profile: state.friends[index],
                onOpen: _openMessage,
              ),
            ),
        ],
      ),
    );
  }

  Widget _requestsPane(FriendsState state) {
    if (state.requests.isEmpty) {
      return const CiervoEmptyState(
        title: 'Sin solicitudes',
        description:
            'Cuando alguien te agregue, podrás aceptar o rechazar aquí.',
        icon: Icons.mail_outline,
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: state.requests.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final item = state.requests[index];
          final highlighted =
              widget.highlightFriendshipId != null &&
              item.friendshipId == widget.highlightFriendshipId;
          return CiervoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _avatar(item.photoUrl),
                  title: Text(item.displayName),
                  subtitle: Text(
                    item.needsTutor
                        ? 'Espera aprobación del tutor'
                        : highlighted
                        ? 'Nueva solicitud'
                        : 'Quiere ser tu amigo',
                  ),
                ),
                Row(
                  children: [
                    if (item.needsTutor && state.isKid)
                      const Expanded(
                        child: Text('Espera a que tu tutor apruebe.'),
                      )
                    else ...[
                      Expanded(
                        child: CiervoButton(
                          label: item.needsTutor ? 'Aprobar' : 'Aceptar',
                          onPressed: item.friendshipId == null
                              ? null
                              : () => context.read<FriendsBloc>().add(
                                  FriendsAccept(
                                    friendshipId: item.friendshipId!,
                                    needsTutor: item.needsTutor,
                                  ),
                                ),
                          dense: true,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: CiervoButton(
                          label: 'Rechazar',
                          variant: CiervoButtonVariant.secondary,
                          onPressed: item.friendshipId == null
                              ? null
                              : () => context.read<FriendsBloc>().add(
                                  FriendsReject(item.friendshipId!),
                                ),
                          dense: true,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _searchPane(FriendsState state) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _runSearch(),
          decoration: const InputDecoration(
            hintText: '@usuario, nombre o CIERVO ID',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Buscar personas que no son amigos'),
          subtitle: const Text(
            'El chat sigue cerrado hasta que acepten la solicitud.',
          ),
          value: state.searchAllowStrangers,
          onChanged: (value) => context.read<FriendsBloc>().add(
            FriendsSetSearchFlags(allowStrangers: value),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Incluir otros países'),
          value: state.searchInternational,
          onChanged: (value) => context.read<FriendsBloc>().add(
            FriendsSetSearchFlags(international: value),
          ),
        ),
        CiervoButton(
          label: 'Buscar',
          onPressed: _runSearch,
          state: state.searching
              ? CiervoButtonState.loading
              : CiervoButtonState.normal,
          icon: Icons.search,
        ),
        if (state.searchHint != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(state.searchHint!),
        ],
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: _syncContacts,
          icon: const Icon(Icons.contacts_outlined),
          label: const Text('Sincronizar agenda'),
        ),
        const SizedBox(height: AppSpacing.md),
        if (state.hits.isEmpty &&
            state.onCiervo.isEmpty &&
            state.searchHint == null)
          const Text(
            'Encuentra el perfil, pide amistad y espera. Encontrar a alguien no autoriza a escribirle.',
          ),
        ...state.hits.map((profile) => _personTile(state, profile)),
        if (state.onCiervo.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            'En Ciervo desde tu agenda',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          ...state.onCiervo.map((item) {
            if (item.userId == null) {
              return ListTile(
                title: Text(item.displayName ?? item.phoneMasked),
                subtitle: const Text('Invitar a Ciervo'),
                trailing: item.inviteUrl == null
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.share_outlined),
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(text: item.inviteUrl!),
                        ),
                      ),
              );
            }
            return _personTile(
              state,
              FriendProfile(
                userId: item.userId!,
                displayName: item.displayName ?? item.phoneMasked,
                username: item.username,
                ciervoUserCode: item.ciervoUserCode,
                photoUrl: item.photoUrl,
                canAddFriend: item.canAddFriend,
                canMessage: item.canMessage,
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _privacyPane(FriendsState state) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(
          'Quién puede encontrarte y escribirte',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Permitir búsqueda de desconocidos'),
          subtitle: const Text(
            'Si está apagado, solo te encuentran quienes ya son amigos.',
          ),
          value: state.privacyStrangers,
          onChanged: (value) => context.read<FriendsBloc>().add(
            FriendsSetPrivacyFlags(strangers: value),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Búsqueda internacional'),
          value: state.privacyInternational,
          onChanged: (value) => context.read<FriendsBloc>().add(
            FriendsSetPrivacyFlags(international: value),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        CiervoButton(
          label: 'Guardar',
          onPressed: () =>
              context.read<FriendsBloc>().add(const FriendsSavePrivacy()),
        ),
      ],
    );
  }

  Widget _personTile(FriendsState state, FriendProfile profile) {
    final busy =
        state.busyUserId == profile.userId || _openingChatId == profile.userId;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _avatar(profile.photoUrl),
      title: Text(profile.displayName),
      subtitle: Text(_statusLabel(profile)),
      trailing: busy
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : profile.canMessage
          ? const Icon(Icons.chat_bubble_outline)
          : profile.canAddFriend
          ? IconButton(
              tooltip: 'Pedir amistad',
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: () =>
                  context.read<FriendsBloc>().add(FriendsAdd(profile.userId)),
            )
          : null,
      onTap: busy ? null : () => _openMessage(profile),
    );
  }

  String _statusLabel(FriendProfile profile) {
    if (profile.canMessage) return 'Ya son amigos · enviar mensaje';
    if (profile.friendshipStatus.contains('rejected')) {
      return 'No aceptó la solicitud. No pueden hablar.';
    }
    if (profile.canAddFriend) return 'Agregar amigo';
    if (profile.needsTutor) return 'Pendiente del tutor';
    if (profile.friendshipStatus.contains('pending')) {
      return 'Solicitud enviada';
    }
    return profile.friendshipStatus;
  }
}

class _FriendCard extends StatelessWidget {
  const _FriendCard({required this.profile, required this.onOpen});

  final FriendProfile profile;
  final ValueChanged<FriendProfile> onOpen;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onOpen(profile),
        borderRadius: AppRadii.card,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: AppRadii.card,
            border: Border.all(
              color: CiervoBrandColors.gold.withValues(alpha: 0.45),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: AppRadii.card,
                    child: profile.photoUrl != null
                        ? Image.network(
                            profile.photoUrl!,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.person_outline,
                              color: CiervoBrandColors.gold,
                              size: 48,
                            ),
                          )
                        : const Icon(
                            Icons.person_outline,
                            color: CiervoBrandColors.gold,
                            size: 48,
                          ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  profile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: CiervoBrandColors.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  profile.canMessage ? 'Enviar mensaje' : 'Ver perfil',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: CiervoBrandColors.goldSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _avatar(String? url) {
  return CircleAvatar(
    backgroundImage: url != null && url.startsWith('http')
        ? NetworkImage(url)
        : null,
    child: url == null ? const Icon(Icons.person_outline) : null,
  );
}
