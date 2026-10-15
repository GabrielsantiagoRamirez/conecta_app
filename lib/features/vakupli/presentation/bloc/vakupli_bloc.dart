import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../data/vakupli_repository.dart';
import '../../domain/entities/vakupli_plan.dart';
import 'vakupli_event.dart';
import 'vakupli_state.dart';

export 'vakupli_event.dart';

class VakupliBloc extends Bloc<VakupliEvent, VakupliState> {
  VakupliBloc(
    this._repository, {
    ProfileRepository? profile,
    ChatRepository? chat,
    WalletRepository? wallet,
  }) : _profile = profile,
       _chat = chat,
       _wallet = wallet,
       super(const VakupliState()) {
    on<VakupliPlansRequested>(_onPlans, transformer: restartable());
    on<VakupliCurrencyRequested>(_onCurrency, transformer: restartable());
    on<VakupliContactsRequested>(_onContacts, transformer: restartable());
    on<VakupliCreatePlanRequested>(_onCreate, transformer: droppable());
    on<VakupliPlanOpened>(_onOpened, transformer: restartable());
    on<VakupliParticipantsRequested>(
      _onParticipants,
      transformer: restartable(),
    );
    on<VakupliInviteRequested>(_onInvite, transformer: droppable());
    on<VakupliPayRequested>(_onPay, transformer: droppable());
    on<VakupliPayConfirmed>(_onPayConfirmed, transformer: droppable());
    on<VakupliPurchaseExtraSlots>(_onExtraSlots, transformer: droppable());
    on<VakupliSendMessage>(_onSend, transformer: droppable());
    on<VakupliUpdateGroup>(_onUpdate, transformer: droppable());
    on<VakupliCancelGroup>(_onCancel, transformer: droppable());
    on<VakupliLeaveGroup>(_onLeave, transformer: droppable());
    on<VakupliDeleteGroup>(_onDelete, transformer: droppable());
  }

  final VakupliRepository _repository;
  final ProfileRepository? _profile;
  final ChatRepository? _chat;
  final WalletRepository? _wallet;

  Future<void> _onPlans(
    VakupliPlansRequested event,
    Emitter<VakupliState> emit,
  ) async {
    emit(
      state.copyWith(
        listStatus: VakupliStatus.loading,
        apiUnavailable: false,
        clearError: true,
      ),
    );
    await _fetchPlans(emit);
  }

  Future<void> _fetchPlans(Emitter<VakupliState> emit) async {
    final result = await _repository.plans();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (plans) => emit(
        state.copyWith(
          listStatus: plans.isEmpty
              ? VakupliStatus.empty
              : VakupliStatus.loaded,
          plans: plans,
          apiUnavailable: false,
          clearError: true,
        ),
      ),
      failure: (error) {
        final message = UserErrorMessage.from(error);
        final lower = message.toLowerCase();
        if (state.plans.isNotEmpty) {
          emit(state.copyWith(listStatus: VakupliStatus.loaded));
          return;
        }
        emit(
          state.copyWith(
            listStatus: VakupliStatus.failure,
            errorMessage: message,
            apiUnavailable:
                lower.contains('404') || lower.contains('not found'),
          ),
        );
      },
    );
  }

  Future<void> _onCurrency(
    VakupliCurrencyRequested event,
    Emitter<VakupliState> emit,
  ) async {
    final profile = _profile;
    if (profile == null) {
      final resolved = CountryRegistration.defaultCountryCode();
      emit(
        state.copyWith(
          countryCode: resolved,
          currency: CountryRegistration.currencyForCountry(resolved),
        ),
      );
      return;
    }
    final result = await profile.getMe();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (me) {
        final country = (me.countryCode ?? '').trim().toUpperCase();
        final resolved = country.isNotEmpty
            ? country
            : CountryRegistration.defaultCountryCode();
        emit(
          state.copyWith(
            countryCode: resolved,
            currency: CountryRegistration.currencyForCountry(resolved),
          ),
        );
      },
      failure: (_) {
        final resolved = CountryRegistration.defaultCountryCode();
        emit(
          state.copyWith(
            countryCode: resolved,
            currency: CountryRegistration.currencyForCountry(resolved),
          ),
        );
      },
    );
  }

  Future<void> _onCreate(
    VakupliCreatePlanRequested event,
    Emitter<VakupliState> emit,
  ) async {
    emit(state.copyWith(creating: true, clearCreateError: true));
    final result = await _repository.createPlan(
      title: event.title,
      totalAmount: event.totalAmount,
      splitOption: event.splitOption,
      description: event.description,
      currency: event.currency,
    );
    if (isClosed || emit.isDone) return;
    await result.when(
      failure: (error) async {
        emit(
          state.copyWith(
            creating: false,
            createError: UserErrorMessage.from(error),
          ),
        );
      },
      success: (_) async {
        emit(
          state.copyWith(
            creating: false,
            clearCreateError: true,
            notice: VakupliNotice.planCreated,
            noticeMessage: 'Plan creado.',
            noticeToken: state.noticeToken + 1,
          ),
        );
        await _fetchPlans(emit);
      },
    );
  }

  Future<void> _onOpened(
    VakupliPlanOpened event,
    Emitter<VakupliState> emit,
  ) async {
    final plan = event.plan;
    emit(
      state.copyWith(
        plan: plan,
        friends: plan.friends,
        messages: plan.messages,
        detailLoading: plan.id != null,
        chatButtons: const [],
      ),
    );
    final groupId = plan.id;
    if (groupId == null) {
      emit(state.copyWith(detailLoading: false));
      return;
    }

    final messagesFuture = _repository.messages(groupId);
    final participantsFuture = _repository.participants(groupId);
    final buttonsFuture = plan.chatId != null ? _chat?.buttons() : null;

    final messages = await messagesFuture;
    if (isClosed || emit.isDone) return;
    messages.when(
      success: (items) =>
          emit(state.copyWith(messages: items, detailLoading: false)),
      failure: (_) => emit(state.copyWith(detailLoading: false)),
    );

    final participants = await participantsFuture;
    if (isClosed || emit.isDone) return;
    participants.when(
      success: (friends) => _emitFriends(emit, friends),
      failure: (_) {},
    );

    if (buttonsFuture == null) return;
    final buttons = await buttonsFuture;
    if (isClosed || emit.isDone) return;
    buttons.when(
      success: (items) => emit(state.copyWith(chatButtons: items)),
      failure: (_) {},
    );
  }

  Future<void> _onParticipants(
    VakupliParticipantsRequested event,
    Emitter<VakupliState> emit,
  ) async {
    await _reloadParticipants(emit, event.groupId);
  }

  Future<void> _onInvite(
    VakupliInviteRequested event,
    Emitter<VakupliState> emit,
  ) async {
    emit(state.copyWith(inviting: true));
    final result = await _repository.inviteToPlan(
      planId: event.planId,
      userId: event.userId,
      amount: event.amount,
    );
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (_) async {
        emit(
          state.copyWith(
            inviting: false,
            notice: VakupliNotice.invited,
            noticeMessage: 'Invitación enviada.',
            noticeToken: state.noticeToken + 1,
          ),
        );
        await _reloadParticipants(emit, event.planId);
      },
      failure: (error) async {
        if (isClosed || emit.isDone) return;
        final message = UserErrorMessage.from(error);
        final upper = message.toUpperCase();
        final raw = error.toString().toUpperCase();
        final capacity =
            upper.contains('CAPACITY_EXCEEDED') ||
            raw.contains('CAPACITY_EXCEEDED') ||
            message.toLowerCase().contains('cupo');
        emit(
          state.copyWith(
            inviting: false,
            notice: capacity
                ? VakupliNotice.capacityExceeded
                : VakupliNotice.actionFailed,
            noticeMessage: message,
            noticeToken: state.noticeToken + 1,
          ),
        );
      },
    );
  }

  Future<void> _onPay(
    VakupliPayRequested event,
    Emitter<VakupliState> emit,
  ) async {
    emit(state.copyWith(paying: true));
    final dueResult = await _repository.pendingContributionDue(event.planId);
    if (isClosed || emit.isDone) return;
    final due = dueResult.when(
      success: (value) => value,
      failure: (_) => (amount: _pendingAmountFallback(), currency: 'COP'),
    );
    final cards = await _loadCards();
    if (isClosed || emit.isDone) return;
    final available = cards.fold<double>(
      0,
      (sum, card) => sum + card.availableBalance,
    );
    final hasPayable = cards.any((card) => card.canSpend(due.amount));
    if (!hasPayable || available < due.amount) {
      emit(
        state.copyWith(
          paying: false,
          dueAmount: due.amount,
          dueCurrency: due.currency,
          cards: cards,
          availableBalance: available,
          notice: VakupliNotice.payNeedsDecision,
          noticeToken: state.noticeToken + 1,
          clearNoticeMessage: true,
        ),
      );
      return;
    }
    final primary =
        cards
            .where((card) => card.isPrimary && card.canSpend(due.amount))
            .firstOrNull ??
        cards.where((card) => card.canSpend(due.amount)).firstOrNull;
    await _pay(
      emit,
      planId: event.planId,
      amount: due.amount,
      currency: due.currency,
      walletCardId: int.tryParse(primary?.id ?? ''),
      cards: cards,
      available: available,
      retry: false,
    );
  }

  Future<void> _onPayConfirmed(
    VakupliPayConfirmed event,
    Emitter<VakupliState> emit,
  ) async {
    await _pay(
      emit,
      planId: event.planId,
      amount: event.amount,
      currency: event.currency,
      walletCardId: event.walletCardId,
      cards: state.cards,
      available: state.availableBalance,
      retry: event.retry,
    );
  }

  Future<void> _pay(
    Emitter<VakupliState> emit, {
    required int planId,
    required double amount,
    required String currency,
    required int? walletCardId,
    required List<WalletCard> cards,
    required double available,
    required bool retry,
  }) async {
    emit(
      state.copyWith(
        paying: true,
        dueAmount: amount,
        dueCurrency: currency,
        cards: cards,
        availableBalance: available,
      ),
    );
    final result = await _repository.paySplit(
      planId: planId,
      amount: amount,
      walletCardId: walletCardId,
    );
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (_) async {
        emit(
          state.copyWith(
            paying: false,
            notice: VakupliNotice.paid,
            noticeMessage: retry
                ? 'Pago del plan registrado.'
                : 'Pago de ${DisplayFormatters.formatMoney(amount, currency: currency)} registrado.',
            noticeToken: state.noticeToken + 1,
          ),
        );
        await _reloadParticipants(emit, planId);
      },
      failure: (error) async {
        if (isClosed || emit.isDone) return;
        final message = UserErrorMessage.from(error);
        final raw = error.toString().toUpperCase();
        final insufficient =
            raw.contains('INSUFFICIENT') ||
            message.toLowerCase().contains('saldo');
        emit(
          state.copyWith(
            paying: false,
            dueAmount: amount,
            dueCurrency: currency,
            cards: cards,
            availableBalance: available,
            notice: insufficient
                ? VakupliNotice.payInsufficient
                : VakupliNotice.actionFailed,
            noticeMessage: message,
            noticeToken: state.noticeToken + 1,
          ),
        );
      },
    );
  }

  Future<List<WalletCard>> _loadCards() async {
    final wallet = _wallet;
    if (wallet == null) return const [];
    final result = await wallet.cards();
    return result.when(
      success: (cards) => cards,
      failure: (_) => const <WalletCard>[],
    );
  }

  double _pendingAmountFallback() {
    final unpaid = state.friends.where(
      (friend) => !friend.hasPaid && friend.amount != null,
    );
    if (unpaid.isNotEmpty) return unpaid.first.amount!;
    final plan = state.plan;
    if (plan == null) return 0;
    final max = plan.maxTotal ?? plan.maxParticipants;
    if (plan.totalAmount > 0 && max > 0) return plan.totalAmount / max;
    return plan.totalAmount;
  }

  Future<void> _onExtraSlots(
    VakupliPurchaseExtraSlots event,
    Emitter<VakupliState> emit,
  ) async {
    emit(state.copyWith(purchasingSlots: true));
    final result = await _repository.purchaseExtraSlots(
      groupId: event.groupId,
      packs: event.packs,
      idempotencyKey: event.idempotencyKey,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (purchase) {
        final current = state.plan;
        final updated = current?.copyWith(
          maxGuests: purchase.maxGuests,
          maxTotal: purchase.maxGuests + 1,
          maxParticipants: purchase.maxGuests + 1,
          purchasedExtraGuests: purchase.purchasedExtraGuests,
          remainingSlots: purchase.remainingSlots,
          extraSlotsPeriodEndsAt: purchase.periodEndsAt,
          extraSlotsPeriodActive: true,
          nextPackPriceUsd: current.nextPackPriceUsd ?? purchase.priceUsd,
        );
        emit(
          state.copyWith(
            purchasingSlots: false,
            plan: updated,
            notice: VakupliNotice.extraSlotsPurchased,
            noticeMessage:
                'Listo: +${purchase.guestsAdded} invitados. '
                'Quedan ${purchase.remainingSlots} cupos.',
            noticeToken: state.noticeToken + 1,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          purchasingSlots: false,
          notice: VakupliNotice.extraSlotsFailed,
          noticeMessage: UserErrorMessage.from(error),
          noticeToken: state.noticeToken + 1,
        ),
      ),
    );
  }

  Future<void> _onSend(
    VakupliSendMessage event,
    Emitter<VakupliState> emit,
  ) async {
    final text = event.text.trim();
    if (text.isEmpty) return;
    emit(state.copyWith(sending: true));
    final result = await _repository.sendMessage(
      planId: event.planId,
      text: text,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (message) => emit(
        state.copyWith(
          sending: false,
          messages: [...state.messages, message],
          notice: VakupliNotice.messageSent,
          noticeToken: state.noticeToken + 1,
          clearNoticeMessage: true,
        ),
      ),
      failure: (_) => emit(state.copyWith(sending: false)),
    );
  }

  Future<void> _onUpdate(
    VakupliUpdateGroup event,
    Emitter<VakupliState> emit,
  ) async {
    final result = await _repository.updateGroup(
      groupId: event.groupId,
      name: event.name,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (plan) => emit(
        state.copyWith(
          plan: plan.copyWith(friends: state.friends, messages: state.messages),
          notice: VakupliNotice.groupUpdated,
          noticeMessage: 'Plan actualizado.',
          noticeToken: state.noticeToken + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: VakupliNotice.actionFailed,
          noticeMessage: UserErrorMessage.from(error),
          noticeToken: state.noticeToken + 1,
        ),
      ),
    );
  }

  Future<void> _onCancel(
    VakupliCancelGroup event,
    Emitter<VakupliState> emit,
  ) async {
    await _groupVoid(
      emit,
      run: () => _repository.cancelGroup(event.groupId),
      onSuccess: () {
        final plan = state.plan;
        emit(
          state.copyWith(
            plan: plan?.copyWith(statusLabel: 'Cancelado'),
            notice: VakupliNotice.groupCancelled,
            noticeMessage: 'Cancelar plan listo.',
            noticeToken: state.noticeToken + 1,
          ),
        );
      },
    );
  }

  Future<void> _onLeave(
    VakupliLeaveGroup event,
    Emitter<VakupliState> emit,
  ) async {
    await _groupVoid(
      emit,
      run: () => _repository.leaveGroup(event.groupId),
      onSuccess: () => emit(
        state.copyWith(
          notice: VakupliNotice.groupLeft,
          noticeMessage: 'Salir listo.',
          noticeToken: state.noticeToken + 1,
        ),
      ),
    );
  }

  Future<void> _onDelete(
    VakupliDeleteGroup event,
    Emitter<VakupliState> emit,
  ) async {
    await _groupVoid(
      emit,
      run: () => _repository.deleteGroup(event.groupId),
      onSuccess: () => emit(
        state.copyWith(
          notice: VakupliNotice.groupDeleted,
          noticeMessage: 'Eliminar listo.',
          noticeToken: state.noticeToken + 1,
        ),
      ),
    );
  }

  Future<void> _groupVoid(
    Emitter<VakupliState> emit, {
    required Future<Result<void>> Function() run,
    required void Function() onSuccess,
  }) async {
    final result = await run();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => onSuccess(),
      failure: (error) => emit(
        state.copyWith(
          notice: VakupliNotice.actionFailed,
          noticeMessage: UserErrorMessage.from(error),
          noticeToken: state.noticeToken + 1,
        ),
      ),
    );
  }

  Future<void> _onContacts(
    VakupliContactsRequested event,
    Emitter<VakupliState> emit,
  ) async {
    emit(
      state.copyWith(
        contactsStatus: VakupliStatus.loading,
        clearContactsError: true,
      ),
    );
    final query = event.query?.trim() ?? '';
    final result = query.isEmpty
        ? await _repository.contacts()
        : await _repository.searchContacts(query: query);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          contacts: items,
          contactsStatus: items.isEmpty
              ? VakupliStatus.empty
              : VakupliStatus.loaded,
          clearContactsError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          contactsStatus: VakupliStatus.failure,
          contactsError: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _reloadParticipants(
    Emitter<VakupliState> emit,
    int groupId,
  ) async {
    final result = await _repository.participants(groupId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (friends) => _emitFriends(emit, friends),
      failure: (_) {},
    );
  }

  void _emitFriends(Emitter<VakupliState> emit, List<VakupliFriend> friends) {
    final plan = state.plan;
    if (plan == null) {
      emit(state.copyWith(friends: friends));
      return;
    }
    final paid = friends.where((friend) => friend.hasPaid).length;
    final used = friends.length;
    final max = plan.maxTotal ?? plan.maxParticipants;
    final remaining = (max - used).clamp(0, max);
    emit(
      state.copyWith(
        friends: friends,
        plan: plan.copyWith(
          friends: friends,
          paidContributions: paid,
          totalContributions: used > 0 ? used : plan.totalContributions,
          participantCount: used,
          usedSlots: used,
          remainingSlots: remaining,
        ),
      ),
    );
  }
}
