import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/loyalty_repository.dart';
import '../../domain/loyalty_commerce.dart';

sealed class LoyaltyBenefitsEvent {
  const LoyaltyBenefitsEvent();
}

final class LoyaltyBenefitsStarted extends LoyaltyBenefitsEvent {
  const LoyaltyBenefitsStarted(this.country);

  final String country;
}

class LoyaltyBenefitsState {
  const LoyaltyBenefitsState({
    this.loading = true,
    this.wallet,
    this.missions = const [],
    this.history = const [],
    this.errorMessage,
  });

  final bool loading;
  final LoyaltyWallet? wallet;
  final List<LoyaltyMission> missions;
  final List<LoyaltyHistoryEntry> history;
  final String? errorMessage;

  LoyaltyBenefitsState copyWith({
    bool? loading,
    LoyaltyWallet? wallet,
    List<LoyaltyMission>? missions,
    List<LoyaltyHistoryEntry>? history,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LoyaltyBenefitsState(
      loading: loading ?? this.loading,
      wallet: wallet ?? this.wallet,
      missions: missions ?? this.missions,
      history: history ?? this.history,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class LoyaltyBenefitsBloc
    extends Bloc<LoyaltyBenefitsEvent, LoyaltyBenefitsState> {
  LoyaltyBenefitsBloc(this._repository) : super(const LoyaltyBenefitsState()) {
    on<LoyaltyBenefitsStarted>(_onStarted);
  }

  final LoyaltyRepository _repository;

  Future<void> _onStarted(
    LoyaltyBenefitsStarted event,
    Emitter<LoyaltyBenefitsState> emit,
  ) async {
    emit(state.copyWith(loading: true, clearError: true));
    final wallet = await _repository.wallet(country: event.country);
    if (isClosed || emit.isDone) return;
    final missions = await _repository.missions();
    if (isClosed || emit.isDone) return;
    final history = await _repository.commerceHistory();
    if (isClosed || emit.isDone) return;
    wallet.when(
      success: (value) => emit(
        state.copyWith(
          loading: false,
          wallet: value,
          missions: missions.when(
            success: (items) => items,
            failure: (_) => state.missions,
          ),
          history: history.when(
            success: (items) => items,
            failure: (_) => state.history,
          ),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }
}
