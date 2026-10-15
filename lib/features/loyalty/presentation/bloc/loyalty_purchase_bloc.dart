import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/loyalty_repository.dart';

sealed class LoyaltyPurchaseEvent {
  const LoyaltyPurchaseEvent();
}

final class LoyaltyProcessPurchase extends LoyaltyPurchaseEvent {
  LoyaltyProcessPurchase({
    required this.idempotencyKey,
    required this.amount,
    required this.currency,
    this.businessId,
    this.paymentIntentId,
  }) : result = Completer<LoyaltyPurchaseResult?>();

  final String idempotencyKey;
  final double amount;
  final String currency;
  final int? businessId;
  final int? paymentIntentId;
  final Completer<LoyaltyPurchaseResult?> result;
}

class LoyaltyPurchaseBloc
    extends Bloc<LoyaltyPurchaseEvent, LoyaltyPurchaseResult?> {
  LoyaltyPurchaseBloc(this._repository) : super(null) {
    on<LoyaltyProcessPurchase>(_onProcess, transformer: droppable());
  }

  final LoyaltyRepository _repository;

  Future<void> _onProcess(
    LoyaltyProcessPurchase event,
    Emitter<LoyaltyPurchaseResult?> emit,
  ) async {
    final result = await _repository.processPurchase(
      idempotencyKey: event.idempotencyKey,
      amount: event.amount,
      currency: event.currency,
      businessId: event.businessId,
      paymentIntentId: event.paymentIntentId,
    );
    if (isClosed || emit.isDone) {
      if (!event.result.isCompleted) event.result.complete(null);
      return;
    }
    final value = result.when(success: (purchase) => purchase, failure: (_) => null);
    emit(value);
    if (!event.result.isCompleted) event.result.complete(value);
  }
}
