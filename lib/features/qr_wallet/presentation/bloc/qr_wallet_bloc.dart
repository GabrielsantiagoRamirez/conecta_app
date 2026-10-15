import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../data/qr_wallet_repository.dart';
import '../../domain/entities/ciervo_qr_item.dart';
import 'qr_wallet_event.dart';
import 'qr_wallet_state.dart';

export 'qr_wallet_event.dart';
export 'qr_wallet_state.dart';

class QrWalletBloc extends Bloc<QrWalletEvent, QrWalletState> {
  QrWalletBloc(this._repository) : super(const QrWalletState()) {
    on<QrWalletLoadRequested>(_onLoad);
    on<QrWalletRefreshItemRequested>(_onRefresh);
    on<QrWalletRedeemRequested>(_onRedeem, transformer: droppable());
    on<QrWalletDetailConsumed>(_onConsumed);
  }

  final QrWalletRepository _repository;

  Future<void> run(QrWalletEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onLoad(
    QrWalletLoadRequested event,
    Emitter<QrWalletState> emit,
  ) async {
    emit(state.copyWith(status: QrWalletStatus.loading, clearError: true));
    final bookingsResult = await _repository.bookings();
    if (_closed(event, emit)) return;
    final ticketsResult = await _repository.tickets();
    if (_closed(event, emit)) return;
    final giftCardsResult = await _repository.giftCards();
    if (_closed(event, emit)) return;
    final rewardHistoryResult = await _repository.rewardHistory();
    if (_closed(event, emit)) return;
    final rewardsCatalogResult = await _repository.rewardsCatalog();
    if (_closed(event, emit)) return;
    final couponsCatalogResult = await _repository.couponsCatalog();
    if (_closed(event, emit)) return;
    final pointsResult = await _repository.rewardPoints();
    if (_closed(event, emit)) return;

    final errors = <String>[];
    final bookings = _items(bookingsResult, errors, 'Reservas');
    final tickets = _items(ticketsResult, errors, 'Entradas');
    final giftCards = _items(giftCardsResult, errors, 'Tarjetas regalo');
    final benefits = [
      ..._items(rewardHistoryResult, errors, 'Mis beneficios'),
      ..._items(rewardsCatalogResult, errors, 'Catalogo de recompensas'),
      ..._items(couponsCatalogResult, errors, 'Catalogo de cupones'),
    ];
    final points = _points(pointsResult, errors);
    emit(
      state.copyWith(
        status: QrWalletStatus.ready,
        bookings: bookings,
        tickets: tickets,
        giftCards: giftCards,
        benefits: benefits,
        points: points,
        clearPoints: points == null,
        errors: errors,
        clearError: true,
      ),
    );
    _finish(event, null);
  }

  Future<void> _onRefresh(
    QrWalletRefreshItemRequested event,
    Emitter<QrWalletState> emit,
  ) async {
    final item = event.item;
    if (item.type == CiervoQrType.ticket && item.id.isNotEmpty) {
      final ticketResult = await _repository.ticket(item.id);
      if (_closed(event, emit)) return;
      final shown = ticketResult.when(
        success: (ticket) {
          emit(
            state.copyWith(
              detail: ticket,
              effect: QrWalletEffect.detail,
              effectSerial: state.effectSerial + 1,
            ),
          );
          return true;
        },
        failure: (_) => false,
      );
      if (shown) {
        _finish(event, true);
        return;
      }
    }
    if ((item.qrId ?? '').isEmpty) {
      emit(
        state.copyWith(
          errorMessage: 'QR no generado para este elemento.',
          effect: QrWalletEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      );
      _finish(event, false);
      return;
    }
    final result = await _repository.getQr(item.qrId!);
    if (_closed(event, emit)) return;
    result.when(
      success: (qr) => emit(
        state.copyWith(
          detail: qr,
          effect: QrWalletEffect.detail,
          effectSerial: state.effectSerial + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          errorMessage: UserErrorMessage.from(error),
          effect: QrWalletEffect.failed,
          effectSerial: state.effectSerial + 1,
        ),
      ),
    );
    _finish(event, null);
  }

  Future<void> _onRedeem(
    QrWalletRedeemRequested event,
    Emitter<QrWalletState> emit,
  ) async {
    final result = await _repository.redeem(event.item);
    if (_closed(event, emit)) return;
    await result.when(
      success: (_) async {
        emit(
          state.copyWith(
            effect: QrWalletEffect.redeemed,
            effectSerial: state.effectSerial + 1,
            clearError: true,
          ),
        );
      },
      failure: (error) async {
        emit(
          state.copyWith(
            errorMessage: UserErrorMessage.from(error),
            effect: QrWalletEffect.failed,
            effectSerial: state.effectSerial + 1,
          ),
        );
      },
    );
    _finish(event, null);
  }

  void _onConsumed(
    QrWalletDetailConsumed event,
    Emitter<QrWalletState> emit,
  ) {
    emit(state.copyWith(clearDetail: true));
    _finish(event, null);
  }

  bool _closed(QrWalletEvent event, Emitter<QrWalletState> emit) {
    if (isClosed || emit.isDone) {
      _finish(event, null);
      return true;
    }
    return false;
  }

  void _finish(QrWalletEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}

List<CiervoQrItem> _items(
  Result<List<CiervoQrItem>> result,
  List<String> errors,
  String label,
) => result.when(
  success: (value) => value,
  failure: (error) {
    errors.add('$label: ${UserErrorMessage.from(error)}');
    return const [];
  },
);

int? _points(Result<int?> result, List<String> errors) => result.when(
  success: (value) => value is int ? value : null,
  failure: (error) {
    errors.add('Mis puntos: ${UserErrorMessage.from(error)}');
    return null;
  },
);
