import '../../../chat/domain/entities/chat_button.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../domain/entities/vakupli_plan.dart';

enum VakupliStatus { initial, loading, loaded, empty, failure, submitting }

enum VakupliNotice {
  none,
  planCreated,
  invited,
  capacityExceeded,
  paid,
  payNeedsDecision,
  payInsufficient,
  extraSlotsPurchased,
  extraSlotsFailed,
  messageSent,
  groupUpdated,
  groupCancelled,
  groupLeft,
  groupDeleted,
  actionFailed,
}

class VakupliState {
  const VakupliState({
    this.listStatus = VakupliStatus.initial,
    this.plans = const [],
    this.apiUnavailable = false,
    this.errorMessage,
    this.currency = 'COP',
    this.countryCode = 'CO',
    this.creating = false,
    this.createError,
    this.plan,
    this.friends = const [],
    this.messages = const [],
    this.chatButtons = const [],
    this.detailLoading = false,
    this.sending = false,
    this.inviting = false,
    this.paying = false,
    this.purchasingSlots = false,
    this.contacts = const [],
    this.contactsStatus = VakupliStatus.initial,
    this.contactsError,
    this.dueAmount,
    this.dueCurrency = 'COP',
    this.cards = const [],
    this.availableBalance = 0,
    this.notice = VakupliNotice.none,
    this.noticeMessage,
    this.noticeToken = 0,
  });

  final VakupliStatus listStatus;
  final List<VakupliPlan> plans;
  final bool apiUnavailable;
  final String? errorMessage;
  final String currency;
  final String countryCode;
  final bool creating;
  final String? createError;
  final VakupliPlan? plan;
  final List<VakupliFriend> friends;
  final List<VakupliMessage> messages;
  final List<ChatButton> chatButtons;
  final bool detailLoading;
  final bool sending;
  final bool inviting;
  final bool paying;
  final bool purchasingSlots;
  final List<VakupliContact> contacts;
  final VakupliStatus contactsStatus;
  final String? contactsError;
  final double? dueAmount;
  final String dueCurrency;
  final List<WalletCard> cards;
  final double availableBalance;
  final VakupliNotice notice;
  final String? noticeMessage;
  final int noticeToken;

  VakupliState copyWith({
    VakupliStatus? listStatus,
    List<VakupliPlan>? plans,
    bool? apiUnavailable,
    String? errorMessage,
    bool clearError = false,
    String? currency,
    String? countryCode,
    bool? creating,
    String? createError,
    bool clearCreateError = false,
    VakupliPlan? plan,
    List<VakupliFriend>? friends,
    List<VakupliMessage>? messages,
    List<ChatButton>? chatButtons,
    bool? detailLoading,
    bool? sending,
    bool? inviting,
    bool? paying,
    bool? purchasingSlots,
    List<VakupliContact>? contacts,
    VakupliStatus? contactsStatus,
    String? contactsError,
    bool clearContactsError = false,
    double? dueAmount,
    String? dueCurrency,
    List<WalletCard>? cards,
    double? availableBalance,
    VakupliNotice? notice,
    String? noticeMessage,
    bool clearNoticeMessage = false,
    int? noticeToken,
  }) {
    return VakupliState(
      listStatus: listStatus ?? this.listStatus,
      plans: plans ?? this.plans,
      apiUnavailable: apiUnavailable ?? this.apiUnavailable,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      currency: currency ?? this.currency,
      countryCode: countryCode ?? this.countryCode,
      creating: creating ?? this.creating,
      createError: clearCreateError ? null : createError ?? this.createError,
      plan: plan ?? this.plan,
      friends: friends ?? this.friends,
      messages: messages ?? this.messages,
      chatButtons: chatButtons ?? this.chatButtons,
      detailLoading: detailLoading ?? this.detailLoading,
      sending: sending ?? this.sending,
      inviting: inviting ?? this.inviting,
      paying: paying ?? this.paying,
      purchasingSlots: purchasingSlots ?? this.purchasingSlots,
      contacts: contacts ?? this.contacts,
      contactsStatus: contactsStatus ?? this.contactsStatus,
      contactsError: clearContactsError
          ? null
          : contactsError ?? this.contactsError,
      dueAmount: dueAmount ?? this.dueAmount,
      dueCurrency: dueCurrency ?? this.dueCurrency,
      cards: cards ?? this.cards,
      availableBalance: availableBalance ?? this.availableBalance,
      notice: notice ?? this.notice,
      noticeMessage: clearNoticeMessage
          ? null
          : noticeMessage ?? this.noticeMessage,
      noticeToken: noticeToken ?? this.noticeToken,
    );
  }
}
