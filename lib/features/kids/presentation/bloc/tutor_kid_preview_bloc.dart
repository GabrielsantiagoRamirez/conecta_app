import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../domain/repositories/kids_repository.dart';

sealed class TutorKidPreviewEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class TutorKidPreviewStarted extends TutorKidPreviewEvent {}

enum TutorKidPreviewStatus { initial, loading, ready }

class TutorKidPreviewState {
  const TutorKidPreviewState({
    this.status = TutorKidPreviewStatus.initial,
    this.wallet,
  });

  final TutorKidPreviewStatus status;
  final Map<String, dynamic>? wallet;

  TutorKidPreviewState copyWith({
    TutorKidPreviewStatus? status,
    Map<String, dynamic>? wallet,
  }) {
    return TutorKidPreviewState(
      status: status ?? this.status,
      wallet: wallet ?? this.wallet,
    );
  }
}

class TutorKidPreviewBloc
    extends Bloc<TutorKidPreviewEvent, TutorKidPreviewState> {
  TutorKidPreviewBloc(this._repository, {required this.childId})
    : super(const TutorKidPreviewState()) {
    on<TutorKidPreviewStarted>(_onStarted, transformer: restartable());
  }

  final KidsRepository _repository;
  final String childId;

  Future<void> run(TutorKidPreviewEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onStarted(
    TutorKidPreviewStarted event,
    Emitter<TutorKidPreviewState> emit,
  ) async {
    try {
      emit(state.copyWith(status: TutorKidPreviewStatus.loading));
      final result = await _repository.childWallet(childId);
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            TutorKidPreviewState(
              status: TutorKidPreviewStatus.ready,
              wallet: value,
            ),
          );
        case Failure():
          emit(const TutorKidPreviewState(status: TutorKidPreviewStatus.ready));
      }
    } finally {
      _finish(event);
    }
  }

  void _finish(TutorKidPreviewEvent event) {
    if (!event.completer.isCompleted) event.completer.complete(null);
  }
}
