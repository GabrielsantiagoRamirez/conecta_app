import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../chat/domain/entities/chat_conversation.dart';
import '../../../kid_me/data/kid_me_repository.dart';

sealed class KidFamilyEvent {
  const KidFamilyEvent();
}

final class KidFamilyStarted extends KidFamilyEvent {
  const KidFamilyStarted();
}

final class KidFamilyShareLocation extends KidFamilyEvent {
  const KidFamilyShareLocation();
}

enum KidFamilyStatus { initial, loading, ready, failure }

class KidFamilyState {
  const KidFamilyState({
    this.status = KidFamilyStatus.initial,
    this.conversation,
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
  });

  final KidFamilyStatus status;
  final ChatConversation? conversation;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;

  KidFamilyState copyWith({
    KidFamilyStatus? status,
    ChatConversation? conversation,
    String? errorMessage,
    String? notice,
    int? noticeSeq,
    bool clearError = false,
  }) {
    return KidFamilyState(
      status: status ?? this.status,
      conversation: conversation ?? this.conversation,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class KidFamilyBloc extends Bloc<KidFamilyEvent, KidFamilyState> {
  KidFamilyBloc(this._repository) : super(const KidFamilyState()) {
    on<KidFamilyStarted>(_onOpen);
    on<KidFamilyShareLocation>(_onShare, transformer: droppable());
  }

  final KidMeRepository _repository;

  Future<void> _onOpen(
    KidFamilyStarted event,
    Emitter<KidFamilyState> emit,
  ) async {
    emit(state.copyWith(status: KidFamilyStatus.loading, clearError: true));
    final result = await _repository.familyChat();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (conversation) => emit(
        state.copyWith(
          status: KidFamilyStatus.ready,
          conversation: conversation,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: KidFamilyStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onShare(
    KidFamilyShareLocation event,
    Emitter<KidFamilyState> emit,
  ) async {
    try {
      final location = await getIt<LocationService>().currentLocation();
      final result = await _repository.shareLocation(
        latitude: location.latitude,
        longitude: location.longitude,
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (_) => emit(
          state.copyWith(
            notice: 'Ubicación compartida con tu familia.',
            noticeSeq: state.noticeSeq + 1,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            notice: UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        ),
      );
    } catch (_) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          notice: 'No pudimos obtener tu ubicación.',
          noticeSeq: state.noticeSeq + 1,
        ),
      );
    }
  }
}
