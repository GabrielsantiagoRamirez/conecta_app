import '../../domain/entities/vakupli_plan.dart';

sealed class VakupliEvent {
  const VakupliEvent();
}

final class VakupliPlansRequested extends VakupliEvent {
  const VakupliPlansRequested();
}

final class VakupliCurrencyRequested extends VakupliEvent {
  const VakupliCurrencyRequested();
}

final class VakupliCreatePlanRequested extends VakupliEvent {
  const VakupliCreatePlanRequested({
    required this.title,
    required this.totalAmount,
    required this.splitOption,
    required this.currency,
    this.description,
  });

  final String title;
  final double totalAmount;
  final VakupliSplitOption splitOption;
  final String currency;
  final String? description;
}

final class VakupliPlanOpened extends VakupliEvent {
  const VakupliPlanOpened(this.plan);

  final VakupliPlan plan;
}

final class VakupliParticipantsRequested extends VakupliEvent {
  const VakupliParticipantsRequested(this.groupId);

  final int groupId;
}

final class VakupliInviteRequested extends VakupliEvent {
  const VakupliInviteRequested({
    required this.planId,
    required this.userId,
    required this.amount,
  });

  final int planId;
  final String userId;
  final double amount;
}

final class VakupliPayRequested extends VakupliEvent {
  const VakupliPayRequested(this.planId);

  final int planId;
}

final class VakupliPayConfirmed extends VakupliEvent {
  const VakupliPayConfirmed({
    required this.planId,
    required this.amount,
    required this.currency,
    this.walletCardId,
    this.retry = false,
  });

  final int planId;
  final double amount;
  final String currency;
  final int? walletCardId;
  final bool retry;
}

final class VakupliPurchaseExtraSlots extends VakupliEvent {
  const VakupliPurchaseExtraSlots({
    required this.groupId,
    required this.packs,
    required this.idempotencyKey,
  });

  final int groupId;
  final int packs;
  final String idempotencyKey;
}

final class VakupliSendMessage extends VakupliEvent {
  const VakupliSendMessage({required this.planId, required this.text});

  final int planId;
  final String text;
}

final class VakupliUpdateGroup extends VakupliEvent {
  const VakupliUpdateGroup({required this.groupId, required this.name});

  final int groupId;
  final String name;
}

final class VakupliCancelGroup extends VakupliEvent {
  const VakupliCancelGroup(this.groupId);

  final int groupId;
}

final class VakupliLeaveGroup extends VakupliEvent {
  const VakupliLeaveGroup(this.groupId);

  final int groupId;
}

final class VakupliDeleteGroup extends VakupliEvent {
  const VakupliDeleteGroup(this.groupId);

  final int groupId;
}

final class VakupliContactsRequested extends VakupliEvent {
  const VakupliContactsRequested({this.query});

  final String? query;
}
