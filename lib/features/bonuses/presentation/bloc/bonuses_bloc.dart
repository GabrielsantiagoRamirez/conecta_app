import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../domain/entities/bonus.dart';
import '../../domain/repositories/bonuses_repository.dart';
import '../utils/bonus_error_messages.dart';

sealed class BonusesEvent {
  const BonusesEvent();
}

final class BonusesCatalogStarted extends BonusesEvent {
  const BonusesCatalogStarted(this.filters, {this.withLocation = false});

  final BonusFilters filters;
  final bool withLocation;
}

final class BonusesMineStarted extends BonusesEvent {
  const BonusesMineStarted({this.pageSize = 30, this.usableOnly = false});

  final int pageSize;
  final bool usableOnly;
}

final class BonusesHistoryStarted extends BonusesEvent {
  const BonusesHistoryStarted();
}

final class BonusesDetailStarted extends BonusesEvent {
  const BonusesDetailStarted(this.bonusId);

  final String bonusId;
}

final class BonusesClaim extends BonusesEvent {
  const BonusesClaim(this.bonusId);

  final String bonusId;
}

final class BonusesRedeem extends BonusesEvent {
  const BonusesRedeem(this.bonusId);

  final String bonusId;
}

enum BonusesStatus { initial, loading, loaded, empty, failure }

class BonusesState {
  const BonusesState({
    this.status = BonusesStatus.initial,
    this.items = const [],
    this.bonus,
    this.errorMessage,
    this.busy = false,
    this.notice,
    this.noticeSeq = 0,
  });

  final BonusesStatus status;
  final List<Bonus> items;
  final Bonus? bonus;
  final String? errorMessage;
  final bool busy;
  final String? notice;
  final int noticeSeq;

  BonusesState copyWith({
    BonusesStatus? status,
    List<Bonus>? items,
    Bonus? bonus,
    String? errorMessage,
    bool? busy,
    String? notice,
    int? noticeSeq,
    bool clearError = false,
  }) {
    return BonusesState(
      status: status ?? this.status,
      items: items ?? this.items,
      bonus: bonus ?? this.bonus,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      busy: busy ?? this.busy,
      notice: notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class BonusesBloc extends Bloc<BonusesEvent, BonusesState> {
  BonusesBloc(this._repository) : super(const BonusesState()) {
    on<BonusesCatalogStarted>(_onCatalog);
    on<BonusesMineStarted>(_onMine);
    on<BonusesHistoryStarted>(_onHistory);
    on<BonusesDetailStarted>(_onDetail);
    on<BonusesClaim>(_onClaim, transformer: droppable());
    on<BonusesRedeem>(_onRedeem, transformer: droppable());
  }

  final BonusesRepository _repository;

  Future<void> _onCatalog(
    BonusesCatalogStarted event,
    Emitter<BonusesState> emit,
  ) async {
    emit(state.copyWith(status: BonusesStatus.loading, clearError: true));
    var filters = event.filters;
    if (event.withLocation) {
      try {
        final location = await getIt<LocationService>().currentLocation();
        filters = event.filters.copyWith(
          nearLat: location.latitude,
          nearLng: location.longitude,
          radiusKm: 25,
        );
      } catch (_) {}
    }
    final result = await _repository.catalog(filters);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: items.isEmpty ? BonusesStatus.empty : BonusesStatus.loaded,
          items: items,
        ),
      ),
      failure: (error) {
        if (event.withLocation) {
          emit(state.copyWith(status: BonusesStatus.empty, items: const []));
          return;
        }
        emit(
          state.copyWith(
            status: BonusesStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _onMine(
    BonusesMineStarted event,
    Emitter<BonusesState> emit,
  ) async {
    emit(state.copyWith(status: BonusesStatus.loading, clearError: true));
    final result = await _repository.myBonuses(pageSize: event.pageSize);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) {
        final visible = event.usableOnly
            ? items
                  .where((bonus) => bonus.status.isUsable && bonus.redeemedAt == null)
                  .toList()
            : items;
        emit(
          state.copyWith(
            status: visible.isEmpty ? BonusesStatus.empty : BonusesStatus.loaded,
            items: visible,
          ),
        );
      },
      failure: (error) {
        if (event.usableOnly) {
          emit(state.copyWith(status: BonusesStatus.empty, items: const []));
          return;
        }
        emit(
          state.copyWith(
            status: BonusesStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _onHistory(
    BonusesHistoryStarted event,
    Emitter<BonusesState> emit,
  ) async {
    emit(state.copyWith(status: BonusesStatus.loading, clearError: true));
    final result = await _repository.history();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: items.isEmpty ? BonusesStatus.empty : BonusesStatus.loaded,
          items: items,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: BonusesStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onDetail(
    BonusesDetailStarted event,
    Emitter<BonusesState> emit,
  ) async {
    emit(state.copyWith(status: BonusesStatus.loading, clearError: true));
    final result = await _repository.detail(event.bonusId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (bonus) =>
          emit(state.copyWith(status: BonusesStatus.loaded, bonus: bonus)),
      failure: (error) => emit(
        state.copyWith(
          status: BonusesStatus.failure,
          errorMessage: BonusErrorMessages.fromObject(error),
        ),
      ),
    );
  }

  Future<void> _onClaim(BonusesClaim event, Emitter<BonusesState> emit) async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    final result = await _repository.claim(event.bonusId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (bonus) => emit(
        state.copyWith(
          busy: false,
          bonus: bonus,
          notice: 'Bono reclamado correctamente.',
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          notice: BonusErrorMessages.fromObject(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onRedeem(
    BonusesRedeem event,
    Emitter<BonusesState> emit,
  ) async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    final result = await _repository.redeem(event.bonusId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (bonus) => emit(
        state.copyWith(
          busy: false,
          bonus: bonus,
          notice: 'Bono redimido correctamente.',
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          busy: false,
          notice: BonusErrorMessages.fromObject(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
