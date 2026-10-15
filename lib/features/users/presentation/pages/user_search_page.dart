import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/permissions/permission_kind.dart';
import '../../../../core/permissions/permission_manager.dart';
import '../../../../core/permissions/widgets/permission_denied_state.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../identity/presentation/identity_contact.dart';
import '../../../chat_payments/presentation/pages/chat_gift_page.dart';
import '../../../chat_payments/presentation/pages/chat_pay_page.dart';
import '../../../wallet/presentation/pages/recharge_by_ciervo_id_page.dart';
import '../../../wallet/presentation/pages/request_money_page.dart';
import '../../../safety/data/models/safety_models.dart';
import '../../../safety/domain/repositories/safety_repository.dart';
import '../../../safety/presentation/widgets/safety_sheets.dart';
import '../../../friends/data/friends_repository.dart';
import '../../data/user_search_repository.dart';
import '../../domain/entities/user_search_result.dart';
import '../bloc/user_search_bloc.dart';

class UserSearchPage extends StatelessWidget {
  const UserSearchPage({
    this.selectMode = false,
    this.pickRecipient = false,
    super.key,
  });

  /// Si es true, devuelve el userId seleccionado con Navigator.pop.
  final bool selectMode;

  /// Si es true, devuelve el [UserSearchResult] al tocar una persona.
  final bool pickRecipient;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => UserSearchBloc(
        getIt<UserSearchRepository>(),
        getIt<FriendsRepository>(),
        getIt<SafetyRepository>(),
      )..add(const UserSearchStarted()),
      child: _UserSearchView(
        selectMode: selectMode,
        pickRecipient: pickRecipient,
      ),
    );
  }
}

class _UserSearchView extends StatefulWidget {
  const _UserSearchView({
    required this.selectMode,
    required this.pickRecipient,
  });

  final bool selectMode;
  final bool pickRecipient;

  @override
  State<_UserSearchView> createState() => _UserSearchViewState();
}

class _UserSearchViewState extends State<_UserSearchView> {
  final _controller = TextEditingController();
  String? _openingChatId;
  bool _askingContacts = false;
  List<UserSearchResult>? _dismissedAgainst;
  final _dismissed = <String>{};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search() {
    context.read<UserSearchBloc>().add(UserSearchQuery(_controller.text));
  }

  Future<void> _matchContacts() async {
    if (_askingContacts) return;
    setState(() => _askingContacts = true);
    final granted = await PermissionManager.instance.ensure(
      context,
      AppPermissionKind.contacts,
    );
    if (!mounted) return;
    setState(() => _askingContacts = false);
    final bloc = context.read<UserSearchBloc>();
    if (!granted) {
      bloc.add(const UserSearchContactsDenied());
      return;
    }
    bloc.add(const UserSearchMatchContacts());
  }

  void _addFriend(UserSearchResult user) {
    final bloc = context.read<UserSearchBloc>();
    if (bloc.state.openingUserId != null || _openingChatId != null) return;
    bloc.add(UserSearchAddFriend(user.userId));
  }

  Future<void> _openDirectChat(UserSearchResult user) async {
    final bloc = context.read<UserSearchBloc>();
    if (bloc.state.openingUserId != null || _openingChatId != null) return;
    setState(() => _openingChatId = user.userId);
    await startCiervoDirectChat(
      context,
      peerUserId: user.userId,
      title: user.fullName,
      requestIfNeeded: true,
    );
    if (!mounted) return;
    setState(() => _openingChatId = null);
  }

  void _hideUser(List<UserSearchResult> results, String userId) {
    setState(() {
      if (!identical(_dismissedAgainst, results)) {
        _dismissed.clear();
        _dismissedAgainst = results;
      }
      _dismissed.add(userId);
    });
  }

  List<UserSearchResult> _visible(UserSearchState state) {
    if (!identical(_dismissedAgainst, state.results)) return state.results;
    return state.results
        .where((user) => !_dismissed.contains(user.userId))
        .toList();
  }

  Future<void> _showUserActions(
    UserSearchResult user,
    List<UserSearchResult> results,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: CircleAvatar(
                backgroundImage: user.photoUrl != null
                    ? NetworkImage(user.photoUrl!)
                    : null,
                child: user.photoUrl == null
                    ? const Icon(Icons.person_outline)
                    : null,
              ),
              title: Text(user.fullName),
              subtitle: Text(
                DisplayFormatters.identityLine(
                      username: user.username,
                      displayName: user.fullName,
                      ciervoId: user.ciervoUserCode,
                    ).isEmpty
                    ? [
                        if (user.distanceLabel.isNotEmpty) user.distanceLabel,
                        if (user.city != null) user.city,
                        if (user.country != null) user.country,
                      ].whereType<String>().join(' · ')
                    : DisplayFormatters.identityLine(
                        username: user.username,
                        displayName: user.fullName,
                        ciervoId: user.ciervoUserCode,
                      ),
              ),
            ),
            const Divider(height: 1),
            if (user.canAddFriend)
              ListTile(
                leading: const Icon(Icons.person_add_alt_1_outlined),
                title: const Text('Agregar amigo'),
                onTap: () {
                  Navigator.pop(context);
                  _addFriend(user);
                },
              ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: const Text('Abrir chat'),
              onTap: () {
                Navigator.pop(context);
                _openDirectChat(user);
              },
            ),
            ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: const Text('Pagar'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(this.context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChatPayPage(
                      initialTargetCiervoCode: user.ciervoUserCode,
                      initialTargetUserId: user.userId,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.card_giftcard_outlined),
              title: const Text('Enviar regalo'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(this.context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChatGiftPage(
                      initialTargetCiervoCode: user.ciervoUserCode,
                      initialTargetUserId: user.userId,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.request_page_outlined),
              title: const Text('Pindunk'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(this.context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RequestMoneyPage(
                      initialPayerCiervoCode: user.ciervoUserCode,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.add_card_outlined),
              title: const Text('Recargar por CIERVO ID'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(this.context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RechargeByCiervoIdPage(
                      initialCiervoCode: user.ciervoUserCode,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Reportar usuario'),
              onTap: () {
                Navigator.pop(context);
                showReportSheet(
                  this.context,
                  targetType: ReportTargetType.user,
                  reportedUserId: int.tryParse(user.userId),
                  subjectLabel: user.fullName,
                  allowBlockUser: true,
                  onCompleted: () => _hideUser(results, user.userId),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.block),
              title: const Text('Bloquear usuario'),
              onTap: () {
                Navigator.pop(context);
                showBlockUserFlow(
                  this.context,
                  userId: int.tryParse(user.userId) ?? 0,
                  displayName: user.fullName,
                  onBlocked: () => _hideUser(results, user.userId),
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<UserSearchBloc, UserSearchState>(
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
        final results = _visible(state);
        final query = _controller.text.trim();
        final busy =
            _askingContacts ||
            state.status == UserSearchStatus.initial ||
            state.loading;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              widget.pickRecipient
                  ? 'Elegir destinatario'
                  : widget.selectMode
                  ? 'Invitar amigo'
                  : 'Buscar personas',
            ),
          ),
          body: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              TextField(
                controller: _controller,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  hintText: 'Nombre, @usuario, CIERVO ID o teléfono',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.arrow_forward),
                    onPressed: busy ? null : _search,
                  ),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Incluir otros países'),
                value: state.includeOtherCountries,
                onChanged: busy
                    ? null
                    : (value) => context.read<UserSearchBloc>().add(
                        UserSearchSetCountries(value),
                      ),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : _matchContacts,
                icon: const Icon(Icons.contacts_outlined),
                label: const Text('Buscar en mis contactos'),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (busy) const LinearProgressIndicator(),
              if (state.contactsPermissionDenied) ...[
                const SizedBox(height: AppSpacing.md),
                PermissionDeniedState(
                  kind: AppPermissionKind.contacts,
                  onRetry: _matchContacts,
                ),
              ] else if (state.errorMessage != null &&
                  !state.isValidationHint) ...[
                const SizedBox(height: AppSpacing.md),
                CiervoErrorState(
                  title: 'No pudimos buscar ahora',
                  description: state.errorMessage!,
                  onRetry: _search,
                ),
              ] else if (state.isValidationHint &&
                  state.errorMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  state.errorMessage!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ] else if (!busy &&
                  state.errorMessage == null &&
                  results.isEmpty &&
                  query.isEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Tus contactos Ciervo aparecen aquí. También puedes buscar o usar la agenda.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (!busy &&
                  !state.contactsPermissionDenied &&
                  state.errorMessage == null &&
                  results.isEmpty &&
                  query.length >= 2)
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.xl),
                  child: CiervoEmptyState(
                    title: 'Sin resultados',
                    description: 'No encontramos contactos con esa búsqueda.',
                    icon: Icons.person_search_outlined,
                  ),
                ),
              ...results.map((user) {
                final opening =
                    state.openingUserId == user.userId ||
                    _openingChatId == user.userId;
                final identity = DisplayFormatters.identityLine(
                  username: user.username,
                  displayName: user.fullName,
                  ciervoId: user.ciervoUserCode,
                );
                final subtitle = [
                  if (identity.isNotEmpty) identity,
                  if (user.phoneMasked != null) user.phoneMasked,
                  if (user.matchedByPhone) 'Contacto del teléfono',
                  if (user.distanceLabel.isNotEmpty) user.distanceLabel,
                  if (user.distanceKm == null && user.city != null) user.city,
                  if (user.country != null) user.country,
                ].join(' · ');
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundImage: user.photoUrl != null
                        ? NetworkImage(user.photoUrl!)
                        : null,
                    child: user.photoUrl == null
                        ? const Icon(Icons.person_outline)
                        : null,
                  ),
                  title: Text(user.fullName),
                  subtitle: subtitle.isEmpty
                      ? const Text('Sin ubicación')
                      : Text(subtitle),
                  trailing: opening
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : user.canStartConversation
                      ? PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'chat') {
                              _openDirectChat(user);
                            } else if (value == 'more') {
                              _showUserActions(user, state.results);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'chat',
                              child: Text('Abrir chat'),
                            ),
                            PopupMenuItem(
                              value: 'more',
                              child: Text('Mas acciones'),
                            ),
                          ],
                        )
                      : user.canAddFriend
                      ? IconButton(
                          tooltip: 'Agregar amigo',
                          onPressed: () => _addFriend(user),
                          icon: const Icon(Icons.person_add_alt_1_outlined),
                        )
                      : const Icon(Icons.block, size: 20),
                  onTap: opening
                      ? null
                      : () {
                          if (widget.pickRecipient) {
                            Navigator.of(context).pop(user);
                            return;
                          }
                          if (widget.selectMode) {
                            Navigator.of(context).pop(user.userId);
                            return;
                          }
                          if (user.canStartConversation) {
                            _openDirectChat(user);
                          } else if (user.canAddFriend) {
                            _addFriend(user);
                          }
                        },
                  onLongPress: !widget.selectMode && !widget.pickRecipient
                      ? () => _showUserActions(user, state.results)
                      : null,
                );
              }),
            ],
          ),
        );
      },
    );
  }
}
