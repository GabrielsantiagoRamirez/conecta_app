import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/repositories/kids_repository.dart';

sealed class GuardianKidNfcEvent {
  final Completer<Object?> completer = Completer<Object?>();
}

final class GuardianKidNfcStarted extends GuardianKidNfcEvent {}

final class GuardianKidNfcAssociate extends GuardianKidNfcEvent {
  GuardianKidNfcAssociate({
    required this.childName,
    required this.cardId,
    required this.cardUid,
    required this.label,
    required this.holderFirstName,
    required this.holderLastName,
    required this.holderDocumentType,
    required this.holderDocumentNumber,
    required this.holderAge,
    required this.holderGender,
  });

  final String childName;
  final String cardId;
  final String cardUid;
  final String label;
  final String holderFirstName;
  final String holderLastName;
  final String holderDocumentType;
  final String holderDocumentNumber;
  final int? holderAge;
  final String holderGender;
}

final class GuardianKidNfcGeneratePublicId extends GuardianKidNfcEvent {
  GuardianKidNfcGeneratePublicId(this.cardId);

  final String cardId;
}

class GuardianKidNfcNotice {
  const GuardianKidNfcNotice(
    this.message, {
    this.pop = false,
    this.copyText,
  });

  final String message;
  final bool pop;
  final String? copyText;
}

enum GuardianKidNfcStatus { initial, loading, ready, submitting }

class GuardianKidNfcState {
  const GuardianKidNfcState({
    this.status = GuardianKidNfcStatus.initial,
    this.cards = const [],
    this.publicId,
    this.submitting = false,
    this.effect,
    this.effectId = 0,
  });

  final GuardianKidNfcStatus status;
  final List<Map<String, dynamic>> cards;
  final String? publicId;
  final bool submitting;
  final GuardianKidNfcNotice? effect;
  final int effectId;

  GuardianKidNfcState copyWith({
    GuardianKidNfcStatus? status,
    List<Map<String, dynamic>>? cards,
    String? publicId,
    bool? submitting,
    GuardianKidNfcNotice? effect,
    bool clearEffect = false,
    int? effectId,
  }) {
    return GuardianKidNfcState(
      status: status ?? this.status,
      cards: cards ?? this.cards,
      publicId: publicId ?? this.publicId,
      submitting: submitting ?? this.submitting,
      effect: clearEffect ? null : effect ?? this.effect,
      effectId: effectId ?? this.effectId,
    );
  }
}

class GuardianKidNfcBloc
    extends Bloc<GuardianKidNfcEvent, GuardianKidNfcState> {
  GuardianKidNfcBloc(this._repository, {required this.childId})
    : super(const GuardianKidNfcState()) {
    on<GuardianKidNfcStarted>(_onStarted, transformer: restartable());
    on<GuardianKidNfcAssociate>(_onAssociate, transformer: droppable());
    on<GuardianKidNfcGeneratePublicId>(
      _onGeneratePublicId,
      transformer: droppable(),
    );
  }

  final KidsRepository _repository;
  final String childId;

  Future<void> run(GuardianKidNfcEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<void> _onStarted(
    GuardianKidNfcStarted event,
    Emitter<GuardianKidNfcState> emit,
  ) async {
    try {
      emit(
        state.copyWith(status: GuardianKidNfcStatus.loading, submitting: false),
      );
      final result = await _repository.childWalletCards(childId);
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            GuardianKidNfcState(
              status: GuardianKidNfcStatus.ready,
              cards: value
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .toList(),
              publicId: state.publicId,
              effectId: state.effectId,
            ),
          );
        case Failure(:final error):
          emit(
            state.copyWith(
              status: GuardianKidNfcStatus.ready,
              cards: const [],
              submitting: false,
              effect: GuardianKidNfcNotice(UserErrorMessage.from(error)),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _onAssociate(
    GuardianKidNfcAssociate event,
    Emitter<GuardianKidNfcState> emit,
  ) async {
    try {
      emit(
        state.copyWith(
          status: GuardianKidNfcStatus.submitting,
          submitting: true,
          clearEffect: true,
        ),
      );
      final result = await _repository.associateChildNfc(
        childId: childId,
        childWalletCardId: event.cardId,
        cardUid: event.cardUid,
        label: event.label,
        holderFirstName: event.holderFirstName,
        holderLastName: event.holderLastName,
        holderDocumentType: event.holderDocumentType,
        holderDocumentNumber: event.holderDocumentNumber,
        holderAge: event.holderAge,
        holderGender: event.holderGender,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          emit(
            state.copyWith(
              status: GuardianKidNfcStatus.ready,
              submitting: false,
              effect: GuardianKidNfcNotice(
                'Tarjeta NFC vinculada para ${event.childName}.',
                pop: true,
              ),
              effectId: state.effectId + 1,
            ),
          );
        case Failure(:final error):
          emit(
            state.copyWith(
              status: GuardianKidNfcStatus.ready,
              submitting: false,
              effect: GuardianKidNfcNotice(UserErrorMessage.from(error)),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  Future<void> _onGeneratePublicId(
    GuardianKidNfcGeneratePublicId event,
    Emitter<GuardianKidNfcState> emit,
  ) async {
    try {
      final result = await _repository.generateChildNfcPublicId(
        childId: childId,
        cardId: event.cardId,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            state.copyWith(
              publicId: value,
              effect: GuardianKidNfcNotice(
                'ID público copiado al portapapeles.',
                copyText: value,
              ),
              effectId: state.effectId + 1,
            ),
          );
        case Failure(:final error):
          emit(
            state.copyWith(
              effect: GuardianKidNfcNotice(UserErrorMessage.from(error)),
              effectId: state.effectId + 1,
            ),
          );
      }
    } finally {
      _finish(event);
    }
  }

  void _finish(GuardianKidNfcEvent event) {
    if (!event.completer.isCompleted) event.completer.complete(null);
  }
}
