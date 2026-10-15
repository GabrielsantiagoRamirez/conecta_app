import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../data/repositories/master_kids_repository.dart';
import '../../domain/models/master_kids_models.dart';

sealed class CreateMasterKidEvent {
  const CreateMasterKidEvent();
}

final class CreateMasterKidStarted extends CreateMasterKidEvent {
  const CreateMasterKidStarted();
}

final class CreateMasterKidSubmitted extends CreateMasterKidEvent {
  const CreateMasterKidSubmitted({
    required this.name,
    required this.birthDate,
    required this.username,
    required this.pin,
  });

  final String name;
  final DateTime? birthDate;
  final String username;
  final String pin;
}

class CreateMasterKidState {
  const CreateMasterKidState({
    this.busy = false,
    this.error,
    this.createdKidId,
    this.submissionNonce = 0,
  });

  final bool busy;
  final String? error;
  final int? createdKidId;
  final int submissionNonce;

  CreateMasterKidState copyWith({
    bool? busy,
    String? error,
    bool clearError = false,
    int? createdKidId,
    int? submissionNonce,
  }) {
    return CreateMasterKidState(
      busy: busy ?? this.busy,
      error: clearError ? null : error ?? this.error,
      createdKidId: createdKidId ?? this.createdKidId,
      submissionNonce: submissionNonce ?? this.submissionNonce,
    );
  }
}

class CreateMasterKidBloc
    extends Bloc<CreateMasterKidEvent, CreateMasterKidState> {
  CreateMasterKidBloc(this._repository) : super(const CreateMasterKidState()) {
    on<CreateMasterKidStarted>(_onStarted);
    on<CreateMasterKidSubmitted>(_onSubmitted, transformer: droppable());
  }

  final MasterKidsRepository _repository;

  void _onStarted(
    CreateMasterKidStarted event,
    Emitter<CreateMasterKidState> emit,
  ) {
    if (isClosed || emit.isDone) return;
  }

  Future<void> _onSubmitted(
    CreateMasterKidSubmitted event,
    Emitter<CreateMasterKidState> emit,
  ) async {
    emit(state.copyWith(busy: true, clearError: true));
    final created = await _repository.createKid(
      CreateKidCommand(name: event.name, birthDate: event.birthDate),
    );
    if (isClosed || emit.isDone) return;
    switch (created) {
      case Failure(:final error):
        emit(
          state.copyWith(
            busy: false,
            error: UserErrorMessage.from(error),
            submissionNonce: state.submissionNonce + 1,
          ),
        );
        return;
      case Success(:final value):
        final account = await _repository.createKidAccount(
          value.kidId,
          CreateKidAccountCommand(username: event.username, pin: event.pin),
        );
        if (isClosed || emit.isDone) return;
        switch (account) {
          case Failure(:final error):
            emit(
              state.copyWith(
                busy: false,
                error: UserErrorMessage.from(error),
                submissionNonce: state.submissionNonce + 1,
              ),
            );
          case Success():
            emit(
              state.copyWith(
                busy: false,
                clearError: true,
                createdKidId: value.kidId,
                submissionNonce: state.submissionNonce + 1,
              ),
            );
        }
    }
  }
}
