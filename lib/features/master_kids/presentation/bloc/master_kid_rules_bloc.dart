import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';

sealed class MasterKidRulesEvent {
  const MasterKidRulesEvent();
}

final class MasterKidRulesStarted extends MasterKidRulesEvent {
  const MasterKidRulesStarted();
}

final class MasterKidRulesMessageDismissed extends MasterKidRulesEvent {
  const MasterKidRulesMessageDismissed();
}

final class MasterKidRulesSubmitted extends MasterKidRulesEvent {
  const MasterKidRulesSubmitted(this.change);

  final MasterKidRulesChange change;
}

sealed class MasterKidRulesChange {
  const MasterKidRulesChange({this.reload = true});

  final bool reload;
}

final class MasterKidRulesLimitsChange extends MasterKidRulesChange {
  const MasterKidRulesLimitsChange(this.command);

  final ChildSpendingLimitCommand command;
}

final class MasterKidRulesScheduleChange extends MasterKidRulesChange {
  const MasterKidRulesScheduleChange(this.command);

  final KidSpendingScheduleCommand command;
}

final class MasterKidRulesCategoriesChange extends MasterKidRulesChange {
  const MasterKidRulesCategoriesChange(this.command);

  final KidCategoriesCommand command;
}

final class MasterKidRulesMerchantAdd extends MasterKidRulesChange {
  const MasterKidRulesMerchantAdd(this.command);

  final KidRuleMerchantCommand command;
}

final class MasterKidRulesMerchantBlock extends MasterKidRulesChange {
  const MasterKidRulesMerchantBlock(this.command);

  final KidRuleMerchantCommand command;
}

final class MasterKidRulesMerchantRemove extends MasterKidRulesChange {
  const MasterKidRulesMerchantRemove({
    required this.merchantId,
    required this.blocked,
  });

  final int merchantId;
  final bool blocked;
}

final class MasterKidRulesCountryAdd extends MasterKidRulesChange {
  const MasterKidRulesCountryAdd(this.command);

  final KidRuleCountryCommand command;
}

final class MasterKidRulesCountryRemove extends MasterKidRulesChange {
  const MasterKidRulesCountryRemove(this.countryCode);

  final String countryCode;
}

final class MasterKidRulesGeofenceAdd extends MasterKidRulesChange {
  const MasterKidRulesGeofenceAdd(this.command);

  final KidGeofenceCommand command;
}

final class MasterKidRulesGeofenceUpdate extends MasterKidRulesChange {
  const MasterKidRulesGeofenceUpdate({
    required this.geofenceId,
    required this.command,
  });

  final int geofenceId;
  final KidGeofenceCommand command;
}

final class MasterKidRulesGeofenceRemove extends MasterKidRulesChange {
  const MasterKidRulesGeofenceRemove(this.geofenceId);

  final int geofenceId;
}

final class MasterKidRulesNfcChange extends MasterKidRulesChange {
  const MasterKidRulesNfcChange({required this.cardId, required this.enabled})
    : super(reload: false);

  final String cardId;
  final bool enabled;
}

class MasterKidRulesState {
  const MasterKidRulesState({
    this.busy = true,
    this.rules,
    this.message,
    this.formNonce = 0,
  });

  final bool busy;
  final KidRulesSnapshot? rules;
  final String? message;
  final int formNonce;

  MasterKidRulesState copyWith({
    bool? busy,
    KidRulesSnapshot? rules,
    String? message,
    bool clearMessage = false,
    int? formNonce,
  }) {
    return MasterKidRulesState(
      busy: busy ?? this.busy,
      rules: rules ?? this.rules,
      message: clearMessage ? null : message ?? this.message,
      formNonce: formNonce ?? this.formNonce,
    );
  }
}

class MasterKidRulesBloc
    extends Bloc<MasterKidRulesEvent, MasterKidRulesState> {
  MasterKidRulesBloc(this._repository, this.kidId)
    : super(const MasterKidRulesState()) {
    on<MasterKidRulesStarted>(_onStarted, transformer: restartable());
    on<MasterKidRulesMessageDismissed>(_onDismissed);
    on<MasterKidRulesSubmitted>(_onSubmitted, transformer: droppable());
  }

  final MasterKidsRepository _repository;
  final int kidId;

  Future<void> _onStarted(
    MasterKidRulesStarted event,
    Emitter<MasterKidRulesState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearMessage: true));
    final result = await _repository.rules(kidId);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(
          state.copyWith(
            busy: false,
            rules: value,
            clearMessage: true,
            formNonce: state.formNonce + 1,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(busy: false, message: UserErrorMessage.from(error)),
        );
    }
  }

  void _onDismissed(
    MasterKidRulesMessageDismissed event,
    Emitter<MasterKidRulesState> emit,
  ) {
    emit(state.copyWith(clearMessage: true));
  }

  Future<void> _onSubmitted(
    MasterKidRulesSubmitted event,
    Emitter<MasterKidRulesState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearMessage: true));
    final failure = await _apply(event.change);
    if (isClosed || emit.isDone) return;
    if (failure != null) {
      emit(state.copyWith(busy: false, message: failure));
      return;
    }
    if (!event.change.reload) {
      emit(state.copyWith(busy: false, message: 'Configuración actualizada.'));
      return;
    }
    final loaded = await _repository.rules(kidId);
    if (isClosed || emit.isDone) return;
    switch (loaded) {
      case Success(:final value):
        emit(
          state.copyWith(
            busy: false,
            rules: value,
            message: 'Configuración actualizada.',
            formNonce: state.formNonce + 1,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(busy: false, message: UserErrorMessage.from(error)),
        );
    }
  }

  Future<String?> _apply(MasterKidRulesChange change) async {
    switch (change) {
      case MasterKidRulesLimitsChange(:final command):
        return _failure(await _repository.updateLimits(kidId, command));
      case MasterKidRulesScheduleChange(:final command):
        return _failure(await _repository.updateSchedule(kidId, command));
      case MasterKidRulesCategoriesChange(:final command):
        return _failure(await _repository.updateCategories(kidId, command));
      case MasterKidRulesMerchantAdd(:final command):
        return _failure(await _repository.addMerchant(kidId, command));
      case MasterKidRulesMerchantBlock(:final command):
        return _failure(await _repository.blockMerchant(kidId, command));
      case MasterKidRulesMerchantRemove(:final merchantId, :final blocked):
        return _failure(
          blocked
              ? await _repository.unblockMerchant(kidId, merchantId)
              : await _repository.removeMerchant(kidId, merchantId),
        );
      case MasterKidRulesCountryAdd(:final command):
        return _failure(await _repository.addCountry(kidId, command));
      case MasterKidRulesCountryRemove(:final countryCode):
        return _failure(await _repository.removeCountry(kidId, countryCode));
      case MasterKidRulesGeofenceAdd(:final command):
        return _failure(await _repository.addGeofence(kidId, command));
      case MasterKidRulesGeofenceUpdate(:final geofenceId, :final command):
        return _failure(
          await _repository.updateGeofence(kidId, geofenceId, command),
        );
      case MasterKidRulesGeofenceRemove(:final geofenceId):
        return _failure(await _repository.removeGeofence(kidId, geofenceId));
      case MasterKidRulesNfcChange(:final cardId, :final enabled):
        return _failure(
          enabled
              ? await _repository.enableNfc(kidId, cardId)
              : await _repository.disableNfc(kidId, cardId),
        );
    }
  }

  String? _failure<T>(Result<T> result) => switch (result) {
    Success() => null,
    Failure(:final error) => UserErrorMessage.from(error),
  };
}
