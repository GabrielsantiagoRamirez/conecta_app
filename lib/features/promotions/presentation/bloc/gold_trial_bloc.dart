import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../memberships/presentation/bloc/membership_bloc.dart';
import '../../data/promotions_repository.dart';

sealed class GoldTrialEvent {
  const GoldTrialEvent();
}

final class GoldTrialCheck extends GoldTrialEvent {
  const GoldTrialCheck();
}

final class GoldTrialClaim extends GoldTrialEvent {
  const GoldTrialClaim();
}

final class GoldTrialDismiss extends GoldTrialEvent {
  const GoldTrialDismiss();
}

class GoldTrialState {
  const GoldTrialState({
    this.checked = false,
    this.eligible = false,
    this.promotion,
    this.claiming = false,
    this.dismissed = false,
    this.notice,
    this.noticeSeq = 0,
    this.claimedMessage,
  });

  final bool checked;
  final bool eligible;
  final CurrentPromotion? promotion;
  final bool claiming;
  final bool dismissed;
  final String? notice;
  final int noticeSeq;
  final String? claimedMessage;

  GoldTrialState copyWith({
    bool? checked,
    bool? eligible,
    CurrentPromotion? promotion,
    bool? claiming,
    bool? dismissed,
    String? notice,
    int? noticeSeq,
    String? claimedMessage,
  }) => GoldTrialState(
    checked: checked ?? this.checked,
    eligible: eligible ?? this.eligible,
    promotion: promotion ?? this.promotion,
    claiming: claiming ?? this.claiming,
    dismissed: dismissed ?? this.dismissed,
    notice: notice ?? this.notice,
    noticeSeq: noticeSeq ?? this.noticeSeq,
    claimedMessage: claimedMessage ?? this.claimedMessage,
  );
}

class GoldTrialBloc extends Bloc<GoldTrialEvent, GoldTrialState> {
  GoldTrialBloc(this._repository) : super(const GoldTrialState()) {
    on<GoldTrialCheck>(_onCheck);
    on<GoldTrialClaim>(_onClaim, transformer: droppable());
    on<GoldTrialDismiss>(_onDismiss, transformer: droppable());
  }

  final PromotionsRepository _repository;

  static GoldTrialBloc create() => GoldTrialBloc(getIt<PromotionsRepository>());

  Future<void> _onCheck(GoldTrialCheck event, Emitter<GoldTrialState> emit) async {
    if (await _repository.wasDismissed()) {
      if (isClosed || emit.isDone) return;
      emit(state.copyWith(checked: true, eligible: false));
      return;
    }
    final result = await _repository.current();
    if (isClosed || emit.isDone) return;
    final promotion = result.when(success: (value) => value, failure: (_) => null);
    final eligible =
        promotion != null &&
        promotion.eligible &&
        promotion.slotsRemaining != 0;
    emit(
      state.copyWith(checked: true, eligible: eligible, promotion: promotion),
    );
  }

  Future<void> _onClaim(GoldTrialClaim event, Emitter<GoldTrialState> emit) async {
    emit(state.copyWith(claiming: true));
    final result = await _repository.claimGoldTrial(acceptedTerms: true);
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (claim) async {
        await _repository.markDismissed();
        if (isClosed || emit.isDone) return;
        if (getIt.isRegistered<MembershipBloc>()) {
          await getIt<MembershipBloc>().run(MembershipLoadFresh(force: true));
        }
        if (isClosed || emit.isDone) return;
        final expires = claim.expiresAt;
        final expiryLabel = expires == null
            ? ''
            : ' Válido hasta ${expires.toLocal().toString().substring(0, 10)}.';
        emit(
          state.copyWith(
            claiming: false,
            dismissed: true,
            claimedMessage: '${claim.message}$expiryLabel',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
      failure: (error) async {
        emit(
          state.copyWith(
            claiming: false,
            notice: UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
    );
  }

  Future<void> _onDismiss(
    GoldTrialDismiss event,
    Emitter<GoldTrialState> emit,
  ) async {
    await _repository.markDismissed();
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(dismissed: true, noticeSeq: state.noticeSeq + 1));
  }
}
