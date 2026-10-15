import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../chat/presentation/widgets/chat_buttons_bar.dart';
import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../core/utils/thousands_separator_input_formatter.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../data/vakupli_repository.dart';
import '../../domain/entities/vakupli_plan.dart';
import '../bloc/vakupli_bloc.dart';
import '../bloc/vakupli_state.dart';
import '../widgets/vakupli_chat_bubble.dart';
import '../widgets/vakupli_friends_group.dart';
import '../widgets/vakupli_plan_card.dart';
import '../widgets/vakupli_split_selector.dart';
import '../widgets/vaku_buy_extra_slots_sheet.dart';
import '../widgets/vaku_insufficient_funds_sheet.dart';
import 'vakupli_contacts_picker_page.dart';

class VakupliPage extends StatelessWidget {
  const VakupliPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          VakupliBloc(
              getIt<VakupliRepository>(),
              profile: getIt<ProfileRepository>(),
            )
            ..add(const VakupliPlansRequested())
            ..add(const VakupliCurrencyRequested()),
      child: const _VakupliPageBody(),
    );
  }
}

class _VakupliPageBody extends StatefulWidget {
  const _VakupliPageBody();

  @override
  State<_VakupliPageBody> createState() => _VakupliPageBodyState();
}

class _VakupliPageBodyState extends State<_VakupliPageBody>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _openPlanDetail(VakupliPlan plan) async {
    if (plan.id == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VakupliPlanDetailPage(
          plan: plan,
          repository: getIt<VakupliRepository>(),
        ),
      ),
    );
    if (!mounted) return;
    context.read<VakupliBloc>().add(const VakupliPlansRequested());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vaku'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Mis planes'),
            Tab(text: 'Crear plan'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _PlansTab(onOpenPlan: _openPlanDetail),
          VakupliCreatePlanTab(onCreated: () => _tabs.animateTo(0)),
        ],
      ),
    );
  }
}

class _PlansTab extends StatelessWidget {
  const _PlansTab({required this.onOpenPlan});

  final void Function(VakupliPlan plan) onOpenPlan;

  Future<void> _reload(BuildContext context) {
    final bloc = context.read<VakupliBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.listStatus == VakupliStatus.loaded ||
          state.listStatus == VakupliStatus.empty ||
          state.listStatus == VakupliStatus.failure,
    );
    bloc.add(const VakupliPlansRequested());
    return done;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VakupliBloc, VakupliState>(
      builder: (context, state) {
        return RefreshIndicator(
          onRefresh: () => _reload(context),
          child:
              state.listStatus == VakupliStatus.initial ||
                  state.listStatus == VakupliStatus.loading
              ? ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: const [CiervoLoadingState(itemCount: 3)],
                )
              : state.listStatus == VakupliStatus.failure && state.plans.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    if (state.apiUnavailable)
                      const CiervoEmptyState(
                        title: 'Vaku próximamente',
                        description:
                            'El módulo social estará disponible cuando el backend lo active.',
                        icon: Icons.groups_outlined,
                      )
                    else
                      CiervoErrorState(
                        title: 'No pudimos cargar tus planes',
                        description:
                            state.errorMessage ?? 'Intenta nuevamente.',
                        onRetry: () => _reload(context),
                      ),
                  ],
                )
              : state.plans.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: const [
                    CiervoEmptyState(
                      title: 'Sin planes activos',
                      description:
                          'Crea un plan y comparte el link con tus amigos.',
                      icon: Icons.event_outlined,
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: state.plans.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final plan = state.plans[index];
                    return GestureDetector(
                      onTap: () => onOpenPlan(plan),
                      child: VakupliPlanCard(plan: plan),
                    );
                  },
                ),
        );
      },
    );
  }
}

class VakupliCreatePlanTab extends StatefulWidget {
  const VakupliCreatePlanTab({required this.onCreated, super.key});

  final VoidCallback onCreated;

  @override
  State<VakupliCreatePlanTab> createState() => _VakupliCreatePlanTabState();
}

class _VakupliCreatePlanTabState extends State<VakupliCreatePlanTab> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  VakupliSplitOption _split = VakupliSplitOption.equal;
  String? _formError;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit(String currency) {
    final amount = DisplayFormatters.parseMoneyInput(_amount.text);
    if (_title.text.trim().isEmpty || amount == null || amount <= 0) {
      setState(() => _formError = 'Completa título y monto.');
      return;
    }
    setState(() => _formError = null);
    context.read<VakupliBloc>().add(
      VakupliCreatePlanRequested(
        title: _title.text.trim(),
        totalAmount: amount,
        splitOption: _split,
        description: _description.text.trim(),
        currency: currency,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<VakupliBloc, VakupliState>(
      listenWhen: (previous, current) =>
          current.noticeToken != previous.noticeToken &&
          current.notice == VakupliNotice.planCreated,
      listener: (context, state) {
        _title.clear();
        _amount.clear();
        _description.clear();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Plan creado.')));
        widget.onCreated();
      },
      builder: (context, state) {
        final countryLabel = CountryRegistration.countryLabel(
          state.countryCode,
        );
        final error = _formError ?? state.createError;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Título del plan'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsSeparatorInputFormatter()],
              decoration: InputDecoration(
                labelText: 'Monto total (${state.currency})',
                hintText: state.currency == 'CLP' ? '20.000' : '20.000',
                prefixText: '\$ ',
                helperText: 'Moneda según tu país de cuenta: $countryLabel',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Descripción (opcional)',
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            VakupliSplitSelector(
              selected: _split,
              onChanged: (value) => setState(() => _split = value),
            ),
            if (error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            CiervoButton(
              label: state.creating ? 'Creando...' : 'Crear plan',
              icon: Icons.add,
              onPressed: state.creating ? null : () => _submit(state.currency),
            ),
          ],
        );
      },
    );
  }
}

class VakupliPlanDetailPage extends StatelessWidget {
  const VakupliPlanDetailPage({
    required this.plan,
    required this.repository,
    super.key,
  });

  final VakupliPlan plan;
  final VakupliRepository repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => VakupliBloc(
        repository,
        chat: getIt<ChatRepository>(),
        wallet: getIt<WalletRepository>(),
      )..add(VakupliPlanOpened(plan)),
      child: _VakupliPlanDetailView(initialPlan: plan),
    );
  }
}

class _VakupliPlanDetailView extends StatefulWidget {
  const _VakupliPlanDetailView({required this.initialPlan});

  final VakupliPlan initialPlan;

  @override
  State<_VakupliPlanDetailView> createState() => _VakupliPlanDetailViewState();
}

class _VakupliPlanDetailViewState extends State<_VakupliPlanDetailView> {
  final _message = TextEditingController();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  VakupliPlan _plan(VakupliState state) => state.plan ?? widget.initialPlan;

  Future<bool> _offerExtraSlots({required String reason}) async {
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sin cupos'),
        content: Text(reason),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'buy'),
            child: const Text('Comprar cupos'),
          ),
        ],
      ),
    );
    if (action != 'buy' || !mounted) return false;
    return _buyExtraSlots();
  }

  Future<bool> _buyExtraSlots() {
    final plan = _plan(context.read<VakupliBloc>().state);
    return showVakuBuyExtraSlotsSheet(context, plan: plan);
  }

  Future<void> _inviteFriend(VakupliPlan plan) async {
    final planId = plan.id;
    if (planId == null) return;
    if (!plan.hasCapacity) {
      final bought = await _offerExtraSlots(
        reason:
            'Sin cupos. ${plan.planCapacityHint}. '
            'Puedes comprar packs de +${plan.extraSlotPackSize} invitados '
            'o mejorar tu membresía.',
      );
      if (!bought || !mounted) return;
      final refreshed = _plan(context.read<VakupliBloc>().state);
      if (!refreshed.hasCapacity) return;
    }
    if (!mounted) return;

    final userId = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const VakupliContactsPickerPage()),
    );
    if (userId == null || !mounted) return;
    final current = _plan(context.read<VakupliBloc>().state);
    final divisor = (current.maxTotal ?? current.maxParticipants) > 0
        ? (current.maxTotal ?? current.maxParticipants)
        : (current.participantCount > 0 ? current.participantCount : 1);
    final perPerson = current.totalAmount > 0
        ? (current.totalAmount / divisor)
        : 10000.0;
    context.read<VakupliBloc>().add(
      VakupliInviteRequested(planId: planId, userId: userId, amount: perPerson),
    );
  }

  Future<void> _resolvePay(VakupliState state) async {
    final planId = state.plan?.id;
    final due = state.dueAmount;
    if (planId == null || due == null) return;
    final cards = state.cards;
    final retry = state.notice == VakupliNotice.payInsufficient;
    final resolution = await showVakuInsufficientFundsSheet(
      context,
      amountDue: due,
      availableBalance: state.availableBalance,
      currency: state.dueCurrency,
      cards: cards,
    );
    if (!mounted || resolution == null) return;
    if (resolution.action == VakuFundsAction.pickCard &&
        resolution.card != null) {
      context.read<VakupliBloc>().add(
        VakupliPayConfirmed(
          planId: planId,
          amount: due,
          currency: state.dueCurrency,
          walletCardId: int.tryParse(resolution.card!.id),
          retry: retry,
        ),
      );
      return;
    }
    await openVakuFundsAction(context, resolution, cards: cards);
  }

  Future<void> _onGroupAction(String action, VakupliPlan plan) async {
    final groupId = plan.id;
    if (groupId == null) return;
    switch (action) {
      case 'edit':
        await _editGroup(plan);
      case 'cancel':
        await _confirm(
          title: 'Cancelar plan',
          body: 'El plan quedará cancelado. ¿Continuar?',
          confirmLabel: 'Cancelar plan',
          onConfirm: () =>
              context.read<VakupliBloc>().add(VakupliCancelGroup(groupId)),
        );
      case 'leave':
        await _confirm(
          title: 'Salir del grupo',
          body: 'Dejarás de ser miembro de este plan.',
          confirmLabel: 'Salir',
          onConfirm: () =>
              context.read<VakupliBloc>().add(VakupliLeaveGroup(groupId)),
        );
      case 'delete':
        await _confirm(
          title: 'Eliminar plan',
          body:
              'Solo el creador puede eliminar. Esta acción no se puede deshacer.',
          confirmLabel: 'Eliminar',
          onConfirm: () =>
              context.read<VakupliBloc>().add(VakupliDeleteGroup(groupId)),
        );
    }
  }

  Future<void> _editGroup(VakupliPlan plan) async {
    final groupId = plan.id;
    if (groupId == null) return;
    final controller = TextEditingController(text: plan.title);
    final name = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Editar plan'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre'),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext, rootNavigator: true).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(
              dialogContext,
              rootNavigator: true,
            ).pop(controller.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    context.read<VakupliBloc>().add(
      VakupliUpdateGroup(groupId: groupId, name: name),
    );
  }

  Future<void> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    required VoidCallback onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext, rootNavigator: true).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext, rootNavigator: true).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    onConfirm();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<VakupliBloc, VakupliState>(
      listenWhen: (previous, current) =>
          current.noticeToken != previous.noticeToken,
      listener: (context, state) async {
        switch (state.notice) {
          case VakupliNotice.messageSent:
            _message.clear();
          case VakupliNotice.payNeedsDecision:
          case VakupliNotice.payInsufficient:
            await _resolvePay(state);
          case VakupliNotice.capacityExceeded:
            await _offerExtraSlots(reason: state.noticeMessage ?? '');
          case VakupliNotice.groupLeft:
          case VakupliNotice.groupDeleted:
            final message = state.noticeMessage;
            if (message != null) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(message)));
            }
            if (context.mounted) Navigator.of(context).pop(true);
          case VakupliNotice.invited:
          case VakupliNotice.paid:
          case VakupliNotice.extraSlotsPurchased:
          case VakupliNotice.groupUpdated:
          case VakupliNotice.groupCancelled:
          case VakupliNotice.actionFailed:
            final message = state.noticeMessage;
            if (message == null || !context.mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(message)));
          case VakupliNotice.none:
          case VakupliNotice.planCreated:
          case VakupliNotice.extraSlotsFailed:
            break;
        }
      },
      builder: (context, state) {
        final plan = _plan(state);
        final friends = state.plan == null ? plan.friends : state.friends;
        final messages = state.plan == null ? plan.messages : state.messages;
        final incomplete = !plan.statusLabel.toLowerCase().contains('complet');
        final loadingMessages = state.plan == null || state.detailLoading;
        return Scaffold(
          appBar: AppBar(
            title: Text(plan.title),
            actions: [
              if (plan.id != null && incomplete)
                PopupMenuButton<String>(
                  onSelected: (action) => _onGroupAction(action, plan),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(
                      value: 'cancel',
                      child: Text('Cancelar plan'),
                    ),
                    PopupMenuItem(
                      value: 'leave',
                      child: Text('Salir del grupo'),
                    ),
                    PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                  ],
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    VakupliPlanCard(plan: plan),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Cupos del grupo: ${plan.participantsLabel}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    VakupliFriendsGroup(friends: friends),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: state.inviting
                                ? null
                                : () => _inviteFriend(plan),
                            icon: const Icon(Icons.person_add_alt_1),
                            label: Text(
                              plan.hasCapacity ? 'Invitar' : 'Sin cupos',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: CiervoButton(
                            label: 'Pagar mi parte',
                            icon: Icons.payments_outlined,
                            onPressed: state.paying || plan.id == null
                                ? null
                                : () => context.read<VakupliBloc>().add(
                                    VakupliPayRequested(plan.id!),
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: state.purchasingSlots ? null : _buyExtraSlots,
                      icon: const Icon(Icons.add_box_outlined),
                      label: Text(
                        plan.nextPackPriceLabel.isNotEmpty
                            ? 'Más cupos (${plan.nextPackPriceLabel})'
                            : 'Comprar cupos extra (+${plan.extraSlotPackSize})',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Chat temporal',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (loadingMessages)
                      const CiervoLoadingState(itemCount: 2)
                    else if (messages.isEmpty)
                      const Text('Aún no hay mensajes en este plan.')
                    else
                      ...messages.map(
                        (msg) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: VakupliChatBubble(message: msg),
                        ),
                      ),
                  ],
                ),
              ),
              if (plan.chatId != null && state.chatButtons.isNotEmpty)
                ChatButtonsBar(
                  buttons: state.chatButtons,
                  conversationId: '${plan.chatId}',
                  enabled: !state.sending,
                ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _message,
                          decoration: const InputDecoration(
                            hintText: 'Escribe un mensaje...',
                          ),
                          onSubmitted: (_) {
                            final id = plan.id;
                            if (id == null) return;
                            context.read<VakupliBloc>().add(
                              VakupliSendMessage(
                                planId: id,
                                text: _message.text,
                              ),
                            );
                          },
                        ),
                      ),
                      IconButton(
                        onPressed: state.sending || plan.id == null
                            ? null
                            : () => context.read<VakupliBloc>().add(
                                VakupliSendMessage(
                                  planId: plan.id!,
                                  text: _message.text,
                                ),
                              ),
                        icon: state.sending
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.send),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
