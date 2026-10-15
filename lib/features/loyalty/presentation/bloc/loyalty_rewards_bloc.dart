import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../data/loyalty_repository.dart';
import '../../domain/loyalty_commerce.dart';

sealed class LoyaltyRewardsEvent {
  const LoyaltyRewardsEvent();
}

final class LoyaltyRewardsStarted extends LoyaltyRewardsEvent {
  const LoyaltyRewardsStarted(this.businessId);

  final int businessId;
}

final class LoyaltyRewardRedeem extends LoyaltyRewardsEvent {
  const LoyaltyRewardRedeem(this.rewardId);

  final int rewardId;
}

class LoyaltyRewardsState {
  const LoyaltyRewardsState({
    this.loading = true,
    this.redeeming = false,
    this.rewards = const [],
    this.code,
    this.errorMessage,
  });

  final bool loading;
  final bool redeeming;
  final List<LoyaltyReward> rewards;
  final String? code;
  final String? errorMessage;

  LoyaltyRewardsState copyWith({
    bool? loading,
    bool? redeeming,
    List<LoyaltyReward>? rewards,
    String? code,
    String? errorMessage,
    bool clearError = false,
    bool clearCode = false,
  }) {
    return LoyaltyRewardsState(
      loading: loading ?? this.loading,
      redeeming: redeeming ?? this.redeeming,
      rewards: rewards ?? this.rewards,
      code: clearCode ? null : code ?? this.code,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class LoyaltyRewardsBloc extends Bloc<LoyaltyRewardsEvent, LoyaltyRewardsState> {
  LoyaltyRewardsBloc(this._repository) : super(const LoyaltyRewardsState()) {
    on<LoyaltyRewardsStarted>(_onStarted);
    on<LoyaltyRewardRedeem>(_onRedeem, transformer: droppable());
  }

  final LoyaltyRepository _repository;
  int? _businessId;

  Future<void> _onStarted(
    LoyaltyRewardsStarted event,
    Emitter<LoyaltyRewardsState> emit,
  ) async {
    _businessId = event.businessId;
    emit(state.copyWith(loading: true, clearError: true));
    final result = await _repository.rewards(event.businessId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (rewards) =>
          emit(state.copyWith(loading: false, rewards: rewards)),
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onRedeem(
    LoyaltyRewardRedeem event,
    Emitter<LoyaltyRewardsState> emit,
  ) async {
    emit(state.copyWith(redeeming: true, clearError: true, clearCode: true));
    final result = await _repository.redeem(
      rewardId: event.rewardId,
      idempotencyKey: IdempotencyKey.generate(),
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) => emit(
        state.copyWith(redeeming: false, code: value.code),
      ),
      failure: (error) => emit(
        state.copyWith(
          redeeming: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
    final businessId = _businessId;
    if (businessId != null && !isClosed) {
      add(LoyaltyRewardsStarted(businessId));
    }
  }
}
