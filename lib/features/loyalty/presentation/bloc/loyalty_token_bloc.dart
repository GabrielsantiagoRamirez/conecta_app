import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../data/loyalty_repository.dart';
import '../../domain/loyalty_commerce.dart';

sealed class LoyaltyTokenEvent {
  const LoyaltyTokenEvent();
}

final class LoyaltyTokenCreate extends LoyaltyTokenEvent {
  const LoyaltyTokenCreate({
    required this.businessId,
    required this.amount,
    required this.purpose,
  });

  final int businessId;
  final num amount;
  final String purpose;
}

class LoyaltyTokenState {
  const LoyaltyTokenState({
    this.creating = false,
    this.token,
    this.errorMessage,
  });

  final bool creating;
  final LoyaltyCashbackToken? token;
  final String? errorMessage;
}

class LoyaltyTokenBloc extends Bloc<LoyaltyTokenEvent, LoyaltyTokenState> {
  LoyaltyTokenBloc(this._repository) : super(const LoyaltyTokenState()) {
    on<LoyaltyTokenCreate>(_onCreate, transformer: droppable());
  }

  final LoyaltyRepository _repository;

  Future<void> _onCreate(
    LoyaltyTokenCreate event,
    Emitter<LoyaltyTokenState> emit,
  ) async {
    emit(const LoyaltyTokenState(creating: true));
    final result = await _repository.createToken(
      businessId: event.businessId,
      amount: event.amount,
      purpose: event.purpose,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (token) => emit(LoyaltyTokenState(token: token)),
      failure: (error) => emit(
        LoyaltyTokenState(errorMessage: UserErrorMessage.from(error)),
      ),
    );
  }
}
