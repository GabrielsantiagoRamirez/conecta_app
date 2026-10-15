import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/child_profile.dart';
import '../../domain/repositories/kids_repository.dart';

sealed class ChildBusinessPaymentEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class ChildBusinessPaymentStarted extends ChildBusinessPaymentEvent {}

final class ChildBusinessPaymentPay extends ChildBusinessPaymentEvent {
  ChildBusinessPaymentPay({
    required this.businessId,
    required this.amount,
    required this.businessName,
    required this.childName,
    this.walletCardId,
  });

  final String businessId;
  final double amount;
  final String businessName;
  final String childName;
  final String? walletCardId;
}

enum ChildBusinessPaymentStatus { initial, loading, ready, paying, failure }

class ChildBusinessPaymentState {
  const ChildBusinessPaymentState({
    this.status = ChildBusinessPaymentStatus.initial,
    this.child,
    this.businesses = const [],
    this.cards = const [],
    this.limits,
    this.wallet,
    this.errorMessage,
    this.effectId = 0,
    this.paymentPayload,
    this.paymentBusinessName,
    this.paymentChildName,
    this.paymentAmount,
    this.actionMessage,
  });

  final ChildBusinessPaymentStatus status;
  final ChildProfile? child;
  final List<Map<String, dynamic>> businesses;
  final List<Map<String, dynamic>> cards;
  final Map<String, dynamic>? limits;
  final Map<String, dynamic>? wallet;
  final String? errorMessage;
  final int effectId;
  final Map<String, dynamic>? paymentPayload;
  final String? paymentBusinessName;
  final String? paymentChildName;
  final double? paymentAmount;
  final String? actionMessage;

  ChildBusinessPaymentState copyWith({
    ChildBusinessPaymentStatus? status,
    ChildProfile? child,
    List<Map<String, dynamic>>? businesses,
    List<Map<String, dynamic>>? cards,
    Map<String, dynamic>? limits,
    Map<String, dynamic>? wallet,
    String? errorMessage,
    bool clearError = false,
    int? effectId,
    Map<String, dynamic>? paymentPayload,
    String? paymentBusinessName,
    String? paymentChildName,
    double? paymentAmount,
    String? actionMessage,
    bool clearPayment = false,
    bool clearAction = false,
  }) {
    return ChildBusinessPaymentState(
      status: status ?? this.status,
      child: child ?? this.child,
      businesses: businesses ?? this.businesses,
      cards: cards ?? this.cards,
      limits: limits ?? this.limits,
      wallet: wallet ?? this.wallet,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      effectId: effectId ?? this.effectId,
      paymentPayload: clearPayment
          ? null
          : paymentPayload ?? this.paymentPayload,
      paymentBusinessName: clearPayment
          ? null
          : paymentBusinessName ?? this.paymentBusinessName,
      paymentChildName: clearPayment
          ? null
          : paymentChildName ?? this.paymentChildName,
      paymentAmount: clearPayment ? null : paymentAmount ?? this.paymentAmount,
      actionMessage: clearAction ? null : actionMessage ?? this.actionMessage,
    );
  }
}

class ChildBusinessPaymentBloc
    extends Bloc<ChildBusinessPaymentEvent, ChildBusinessPaymentState> {
  ChildBusinessPaymentBloc(this._repository, {required this.childId})
    : super(const ChildBusinessPaymentState()) {
    on<ChildBusinessPaymentStarted>(_onStarted, transformer: restartable());
    on<ChildBusinessPaymentPay>(_onPay, transformer: droppable());
  }

  final KidsRepository _repository;
  final String childId;

  Future<void> run(ChildBusinessPaymentEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onStarted(
    ChildBusinessPaymentStarted event,
    Emitter<ChildBusinessPaymentState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          status: ChildBusinessPaymentStatus.loading,
          clearError: true,
        ),
      );
      final childResult = await _repository.child(childId);
      if (isClosed || emit.isDone) return;
      final businessesResult = await _repository.allowedBusinesses(childId);
      if (isClosed || emit.isDone) return;
      final limitsResult = await _repository.spendingLimits(childId);
      if (isClosed || emit.isDone) return;
      final walletResult = await _repository.childWallet(childId);
      if (isClosed || emit.isDone) return;
      final cardsResult = await _repository.childWalletCards(childId);
      if (isClosed || emit.isDone) return;

      ChildProfile? child;
      String? error;
      childResult.when(
        success: (value) => child = value,
        failure: (e) => error = UserErrorMessage.from(e),
      );
      final businesses = <Map<String, dynamic>>[];
      businessesResult.when(
        success: (items) {
          businesses.addAll(
            _asMaps(
              items,
            ).where((item) => _isAllowedBusiness(item)),
          );
        },
        failure: (e) => error ??= UserErrorMessage.from(e),
      );
      Map<String, dynamic>? limits;
      limitsResult.when(
        success: (value) => limits = value,
        failure: (e) => error ??= UserErrorMessage.from(e),
      );
      Map<String, dynamic>? wallet;
      walletResult.when(
        success: (value) => wallet = value,
        failure: (e) => error ??= UserErrorMessage.from(e),
      );
      final cards = <Map<String, dynamic>>[];
      cardsResult.when(
        success: (items) => cards.addAll(_asMaps(items)),
        failure: (e) => error ??= UserErrorMessage.from(e),
      );

      emit(
        ChildBusinessPaymentState(
          status: child == null && error != null
              ? ChildBusinessPaymentStatus.failure
              : ChildBusinessPaymentStatus.ready,
          child: child,
          businesses: businesses,
          cards: cards,
          limits: limits,
          wallet: wallet,
          errorMessage: error,
          effectId: state.effectId,
        ),
      );
    } finally {
      _finish(event);
    }
  }

  Future<void> _onPay(
    ChildBusinessPaymentPay event,
    Emitter<ChildBusinessPaymentState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          status: ChildBusinessPaymentStatus.paying,
          clearAction: true,
          clearPayment: true,
        ),
      );
      final idempotencyKey =
          'kids-pay-$childId-${event.businessId}-${DateTime.now().microsecondsSinceEpoch}';
      final result = await _repository.payKidsBusiness(
        childProfileId: childId,
        businessId: event.businessId,
        amount: event.amount,
        walletCardId: event.walletCardId,
        idempotencyKey: idempotencyKey,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            state.copyWith(
              status: ChildBusinessPaymentStatus.ready,
              clearAction: true,
              paymentPayload: value,
              paymentBusinessName: event.businessName,
              paymentChildName: event.childName,
              paymentAmount: event.amount,
              effectId: state.effectId + 1,
            ),
          );
        case Failure(:final error):
          emit(
            state.copyWith(
              status: ChildBusinessPaymentStatus.ready,
              clearPayment: true,
              actionMessage: UserErrorMessage.from(error),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  void _finish(ChildBusinessPaymentEvent event) {
    if (!event.completer.isCompleted) event.completer.complete(null);
  }
}

List<Map<String, dynamic>> _asMaps(List<dynamic> items) {
  return items
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

bool _isAllowedBusiness(Map<String, dynamic> item) {
  final allowed = item['isAllowed'];
  if (allowed is bool) return allowed;
  return true;
}
