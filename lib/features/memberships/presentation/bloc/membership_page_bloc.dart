import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../payments/domain/entities/payment_config.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../wallet/domain/entities/nfc_models.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../../data/memberships_repository.dart';
import '../../domain/entities/membership_plan.dart';

sealed class MembershipPageEvent {
  const MembershipPageEvent();
}

final class MembershipPageLoad extends MembershipPageEvent {
  const MembershipPageLoad();
}

final class MembershipPageSubscribe extends MembershipPageEvent {
  const MembershipPageSubscribe({
    required this.planId,
    required this.planName,
    required this.isFree,
    required this.supportsCheckout,
  });

  final String planId;
  final String planName;
  final bool isFree;
  final bool supportsCheckout;
}

final class MembershipPagePollCheckout extends MembershipPageEvent {
  const MembershipPagePollCheckout({required this.intentId, required this.planName});

  final String intentId;
  final String planName;
}

final class MembershipPageCancel extends MembershipPageEvent {
  const MembershipPageCancel();
}

enum MembershipPageStatus { initial, loading, loaded, failure }

class MembershipPageState {
  const MembershipPageState({
    this.status = MembershipPageStatus.initial,
    this.plans = const [],
    this.membership = const {},
    this.benefits = const {},
    this.invoices = const [],
    this.physicalCards = const [],
    this.subscribingPlanId,
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
    this.checkoutUrl,
    this.checkoutIntentId,
    this.checkoutPlanName,
    this.checkoutSeq = 0,
    this.refreshGlobalSeq = 0,
  });

  final MembershipPageStatus status;
  final List<MembershipPlan> plans;
  final Map<String, dynamic> membership;
  final Map<String, dynamic> benefits;
  final List<Map<String, dynamic>> invoices;
  final List<PhysicalNfcCard> physicalCards;
  final String? subscribingPlanId;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;
  final String? checkoutUrl;
  final String? checkoutIntentId;
  final String? checkoutPlanName;
  final int checkoutSeq;
  final int refreshGlobalSeq;

  MembershipPageState copyWith({
    MembershipPageStatus? status,
    List<MembershipPlan>? plans,
    Map<String, dynamic>? membership,
    Map<String, dynamic>? benefits,
    List<Map<String, dynamic>>? invoices,
    List<PhysicalNfcCard>? physicalCards,
    String? subscribingPlanId,
    bool clearSubscribing = false,
    String? errorMessage,
    bool clearError = false,
    String? notice,
    int? noticeSeq,
    String? checkoutUrl,
    String? checkoutIntentId,
    String? checkoutPlanName,
    int? checkoutSeq,
    int? refreshGlobalSeq,
  }) => MembershipPageState(
    status: status ?? this.status,
    plans: plans ?? this.plans,
    membership: membership ?? this.membership,
    benefits: benefits ?? this.benefits,
    invoices: invoices ?? this.invoices,
    physicalCards: physicalCards ?? this.physicalCards,
    subscribingPlanId: clearSubscribing
        ? null
        : subscribingPlanId ?? this.subscribingPlanId,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    notice: notice ?? this.notice,
    noticeSeq: noticeSeq ?? this.noticeSeq,
    checkoutUrl: checkoutUrl ?? this.checkoutUrl,
    checkoutIntentId: checkoutIntentId ?? this.checkoutIntentId,
    checkoutPlanName: checkoutPlanName ?? this.checkoutPlanName,
    checkoutSeq: checkoutSeq ?? this.checkoutSeq,
    refreshGlobalSeq: refreshGlobalSeq ?? this.refreshGlobalSeq,
  );
}

class MembershipPageBloc extends Bloc<MembershipPageEvent, MembershipPageState> {
  MembershipPageBloc(
    this._memberships,
    this._profile,
    this._payments,
    this._wallet,
  ) : super(const MembershipPageState()) {
    on<MembershipPageLoad>(_onLoad);
    on<MembershipPageSubscribe>(_onSubscribe, transformer: droppable());
    on<MembershipPagePollCheckout>(_onPoll, transformer: droppable());
    on<MembershipPageCancel>(_onCancel, transformer: droppable());
  }

  final MembershipsRepository _memberships;
  final ProfileRepository _profile;
  final PaymentsRepository _payments;
  final WalletRepository _wallet;

  Future<void> _onLoad(
    MembershipPageLoad event,
    Emitter<MembershipPageState> emit,
  ) async {
    emit(state.copyWith(status: MembershipPageStatus.loading, clearError: true));
    final profileResult = await _profile.getMe();
    if (isClosed || emit.isDone) return;
    final countryCode = profileResult.when(
      success: (profile) => (profile.countryCode ?? '').trim().isNotEmpty
          ? profile.countryCode!.trim().toUpperCase()
          : CountryRegistration.defaultCountryCode(),
      failure: (_) => CountryRegistration.defaultCountryCode(),
    );
    final plansResult = await _memberships.clientPlans(countryCode: countryCode);
    if (isClosed || emit.isDone) return;
    final meResult = await _memberships.myMembership();
    if (isClosed || emit.isDone) return;
    final benefitsResult = await _memberships.benefits();
    if (isClosed || emit.isDone) return;
    final invoicesResult = await _memberships.invoices();
    if (isClosed || emit.isDone) return;
    final cardsResult = await _wallet.physicalNfcCards();
    if (isClosed || emit.isDone) return;

    String? error;
    var plans = state.plans;
    plansResult.when(
      success: (value) => plans = value,
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    if (error != null) {
      emit(
        state.copyWith(
          status: MembershipPageStatus.failure,
          errorMessage: error,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        status: MembershipPageStatus.loaded,
        plans: plans,
        membership: meResult.when(success: (v) => v, failure: (_) => const {}),
        benefits: benefitsResult.when(
          success: (v) => v,
          failure: (_) => const {},
        ),
        invoices: invoicesResult.when(
          success: (v) => v,
          failure: (_) => const [],
        ),
        physicalCards: cardsResult.when(
          success: (v) => v,
          failure: (_) => const [],
        ),
      ),
    );
  }

  Future<void> _onSubscribe(
    MembershipPageSubscribe event,
    Emitter<MembershipPageState> emit,
  ) async {
    emit(state.copyWith(subscribingPlanId: event.planId));
    if (event.isFree) {
      final result = await _memberships.subscribeFree(planId: event.planId);
      if (isClosed || emit.isDone) return;
      result.when(
        success: (_) {
          emit(
            state.copyWith(
              clearSubscribing: true,
              notice: 'Plan ${event.planName} activado.',
              noticeSeq: state.noticeSeq + 1,
              refreshGlobalSeq: state.refreshGlobalSeq + 1,
            ),
          );
          add(const MembershipPageLoad());
        },
        failure: (error) => emit(
          state.copyWith(
            clearSubscribing: true,
            notice: UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        ),
      );
      return;
    }

    if (!event.supportsCheckout) {
      emit(
        state.copyWith(
          clearSubscribing: true,
          notice: 'Este plan no admite checkout automatico.',
          noticeSeq: state.noticeSeq + 1,
        ),
      );
      return;
    }

    final configResult = await _payments.config();
    if (isClosed || emit.isDone) return;
    final configBlock = configResult.when(
      success: (config) => config.mercadoPagoBlockReason,
      failure: (_) => null,
    );
    if (configBlock != null) {
      emit(
        state.copyWith(
          clearSubscribing: true,
          notice: configBlock,
          noticeSeq: state.noticeSeq + 1,
        ),
      );
      return;
    }

    final key =
        'membership-${event.planId}-${DateTime.now().microsecondsSinceEpoch}';
    final intentResult = await _payments.createMembershipSubscribeIntent(
      membershipPlanId: event.planId,
      idempotencyKey: key,
    );
    if (isClosed || emit.isDone) return;
    intentResult.when(
      success: (intent) {
        if (intent.assumedDefaultCountry) {
          emit(
            state.copyWith(
              clearSubscribing: true,
              notice: PaymentConfig.assumedCountryUserMessage,
              noticeSeq: state.noticeSeq + 1,
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            checkoutUrl: intent.checkoutUrl,
            checkoutIntentId: intent.id,
            checkoutPlanName: event.planName,
            checkoutSeq: state.checkoutSeq + 1,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          clearSubscribing: true,
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onPoll(
    MembershipPagePollCheckout event,
    Emitter<MembershipPageState> emit,
  ) async {
    final poll = await _payments.pollIntent(event.intentId);
    if (isClosed || emit.isDone) return;
    poll.when(
      success: (finalIntent) {
        if (finalIntent.isApproved) {
          emit(
            state.copyWith(
              clearSubscribing: true,
              notice: 'Plan ${event.planName} activado.',
              noticeSeq: state.noticeSeq + 1,
              refreshGlobalSeq: state.refreshGlobalSeq + 1,
            ),
          );
          add(const MembershipPageLoad());
        } else if (finalIntent.isRejected) {
          emit(
            state.copyWith(
              clearSubscribing: true,
              notice: 'Pago rechazado. Intenta nuevamente.',
              noticeSeq: state.noticeSeq + 1,
            ),
          );
        } else {
          emit(
            state.copyWith(
              clearSubscribing: true,
              notice:
                  'Pago ${finalIntent.statusLabel.toLowerCase()}. Consulta tu historial.',
              noticeSeq: state.noticeSeq + 1,
            ),
          );
        }
      },
      failure: (error) => emit(
        state.copyWith(
          clearSubscribing: true,
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onCancel(
    MembershipPageCancel event,
    Emitter<MembershipPageState> emit,
  ) async {
    final result = await _memberships.cancel();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) {
        emit(
          state.copyWith(
            notice: 'Plan cancelado. Ahora estás en Free.',
            noticeSeq: state.noticeSeq + 1,
            refreshGlobalSeq: state.refreshGlobalSeq + 1,
          ),
        );
        add(const MembershipPageLoad());
      },
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
