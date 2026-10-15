import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/family_payment_card.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class PaymentRequestCardsEvent {
  const PaymentRequestCardsEvent();
}

final class PaymentRequestCardsLoad extends PaymentRequestCardsEvent {
  const PaymentRequestCardsLoad();
}

enum PaymentRequestCardsStatus { initial, loading, ready }

class PaymentRequestCardsState {
  const PaymentRequestCardsState({
    this.status = PaymentRequestCardsStatus.initial,
    this.cards = const [],
  });

  final PaymentRequestCardsStatus status;
  final List<FamilyPaymentCard> cards;

  PaymentRequestCardsState copyWith({
    PaymentRequestCardsStatus? status,
    List<FamilyPaymentCard>? cards,
  }) {
    return PaymentRequestCardsState(
      status: status ?? this.status,
      cards: cards ?? this.cards,
    );
  }
}

class PaymentRequestCardsBloc
    extends Bloc<PaymentRequestCardsEvent, PaymentRequestCardsState> {
  PaymentRequestCardsBloc(this._repository)
    : super(const PaymentRequestCardsState()) {
    on<PaymentRequestCardsLoad>(_onLoad);
  }

  final FamilyPaymentsRepository _repository;

  Future<void> _onLoad(
    PaymentRequestCardsLoad event,
    Emitter<PaymentRequestCardsState> emit,
  ) async {
    emit(state.copyWith(status: PaymentRequestCardsStatus.loading));
    final result = await _repository.listCards();
    if (isClosed || emit.isDone) return;
    final cards = switch (result) {
      Success(:final value) => value.where((card) => card.isActive).toList(),
      Failure() => const <FamilyPaymentCard>[],
    };
    emit(state.copyWith(status: PaymentRequestCardsStatus.ready, cards: cards));
  }
}
