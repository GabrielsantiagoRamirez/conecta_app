import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../loyalty/data/loyalty_repository.dart';
import '../../data/cashback_repository.dart';

sealed class CashbackEvent {
  const CashbackEvent();
}

final class CashbackStarted extends CashbackEvent {
  const CashbackStarted();
}

final class CashbackRedeem extends CashbackEvent {
  const CashbackRedeem({required this.points, this.note});

  final int points;
  final String? note;
}

enum CashbackStatus { initial, loading, loaded, failure }

class CashbackState {
  const CashbackState({
    this.status = CashbackStatus.initial,
    this.summary,
    this.balance,
    this.history = const [],
    this.errors = const [],
    this.redeeming = false,
    this.notice,
    this.noticeSeq = 0,
  });

  final CashbackStatus status;
  final LoyaltySummary? summary;
  final PointsBalance? balance;
  final List<Map<String, dynamic>> history;
  final List<String> errors;
  final bool redeeming;
  final String? notice;
  final int noticeSeq;

  CashbackState copyWith({
    CashbackStatus? status,
    LoyaltySummary? summary,
    PointsBalance? balance,
    List<Map<String, dynamic>>? history,
    List<String>? errors,
    bool? redeeming,
    String? notice,
    int? noticeSeq,
  }) {
    return CashbackState(
      status: status ?? this.status,
      summary: summary ?? this.summary,
      balance: balance ?? this.balance,
      history: history ?? this.history,
      errors: errors ?? this.errors,
      redeeming: redeeming ?? this.redeeming,
      notice: notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class CashbackBloc extends Bloc<CashbackEvent, CashbackState> {
  CashbackBloc(this._cashback, this._loyalty) : super(const CashbackState()) {
    on<CashbackStarted>(_onLoad);
    on<CashbackRedeem>(_onRedeem, transformer: droppable());
  }

  final CashbackRepository _cashback;
  final LoyaltyRepository _loyalty;

  Future<void> _onLoad(
    CashbackStarted event,
    Emitter<CashbackState> emit,
  ) async {
    emit(state.copyWith(status: CashbackStatus.loading));
    final results = await Future.wait([
      _loyalty.summary(),
      _cashback.pointsBalance(),
      _cashback.pointsHistory(),
    ]);
    if (isClosed || emit.isDone) return;
    final errors = <String>[];
    final summary = (results[0] as Result<LoyaltySummary>).when(
      success: (value) => value,
      failure: (error) {
        errors.add('Resumen: ${UserErrorMessage.from(error)}');
        return null;
      },
    );
    final balance = (results[1] as Result<PointsBalance>).when(
      success: (value) => value,
      failure: (error) {
        errors.add('Balance: ${UserErrorMessage.from(error)}');
        return null;
      },
    );
    final history = (results[2] as Result<List<Map<String, dynamic>>>).when(
      success: (value) => value,
      failure: (_) => const <Map<String, dynamic>>[],
    );
    emit(
      CashbackState(
        status: CashbackStatus.loaded,
        summary: summary,
        balance: balance,
        history: history,
        errors: errors,
      ),
    );
  }

  Future<void> _onRedeem(
    CashbackRedeem event,
    Emitter<CashbackState> emit,
  ) async {
    emit(state.copyWith(redeeming: true));
    final result = await _cashback.redeemPoints(
      points: event.points,
      note: event.note,
    );
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(redeeming: false));
    result.when(
      success: (_) {
        emit(
          state.copyWith(
            notice: 'Canjeaste ${event.points} puntos.',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
        add(const CashbackStarted());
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
