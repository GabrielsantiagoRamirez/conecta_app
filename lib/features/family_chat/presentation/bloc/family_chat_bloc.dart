import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/notifications/notifications_sync.dart';
import '../../../chat/domain/entities/chat_conversation.dart';
import '../../../kids/data/dtos/child_profile_dto.dart';
import '../../data/family_chat_repository.dart';
import '../../domain/entities/family_member.dart';

sealed class FamilyChatEvent {
  const FamilyChatEvent();
}

final class FamilyChatStarted extends FamilyChatEvent {
  const FamilyChatStarted({this.silent = false});

  final bool silent;
}

final class FamilyChatLoadPicker extends FamilyChatEvent {
  const FamilyChatLoadPicker();
}

final class FamilyChatCreate extends FamilyChatEvent {
  const FamilyChatCreate({required this.childId, required this.participantUserId});

  final String childId;
  final String participantUserId;
}

final class FamilyChatClearCreated extends FamilyChatEvent {
  const FamilyChatClearCreated();
}

enum FamilyChatStatus { initial, loading, loaded, failure }

class FamilyChatState {
  const FamilyChatState({
    this.status = FamilyChatStatus.initial,
    this.items = const [],
    this.members = const [],
    this.children = const [],
    this.errorMessage,
    this.notice,
    this.noticeSeq = 0,
    this.created,
    this.pickerReady = false,
    this.pickerSeq = 0,
  });

  final FamilyChatStatus status;
  final List<ChatConversation> items;
  final List<FamilyMember> members;
  final List<ChildProfileDto> children;
  final String? errorMessage;
  final String? notice;
  final int noticeSeq;
  final ChatConversation? created;
  final bool pickerReady;
  final int pickerSeq;

  FamilyChatState copyWith({
    FamilyChatStatus? status,
    List<ChatConversation>? items,
    List<FamilyMember>? members,
    List<ChildProfileDto>? children,
    String? errorMessage,
    String? notice,
    int? noticeSeq,
    ChatConversation? created,
    bool? pickerReady,
    int? pickerSeq,
    bool clearError = false,
    bool clearCreated = false,
    bool clearNotice = false,
  }) {
    return FamilyChatState(
      status: status ?? this.status,
      items: items ?? this.items,
      members: members ?? this.members,
      children: children ?? this.children,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
      created: clearCreated ? null : created ?? this.created,
      pickerReady: pickerReady ?? this.pickerReady,
      pickerSeq: pickerSeq ?? this.pickerSeq,
    );
  }
}

class FamilyChatBloc extends Bloc<FamilyChatEvent, FamilyChatState> {
  FamilyChatBloc(this._repository) : super(const FamilyChatState()) {
    on<FamilyChatStarted>(_onLoad);
    on<FamilyChatLoadPicker>(_onPicker);
    on<FamilyChatCreate>(_onCreate);
    on<FamilyChatClearCreated>(
      (event, emit) => emit(state.copyWith(clearCreated: true, pickerReady: false)),
    );
  }

  final FamilyChatRepository _repository;
  StreamSubscription<void>? _sync;

  @override
  Future<void> close() {
    _sync?.cancel();
    return super.close();
  }

  Future<void> _onLoad(
    FamilyChatStarted event,
    Emitter<FamilyChatState> emit,
  ) async {
    _sync ??= getIt<NotificationsSync>().onRefresh.listen((_) {
      if (!isClosed) add(const FamilyChatStarted(silent: true));
    });
    if (!event.silent) {
      emit(state.copyWith(status: FamilyChatStatus.loading, clearError: true));
    }
    final result = await _repository.conversations();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(status: FamilyChatStatus.loaded, items: items),
      ),
      failure: (error) {
        if (event.silent) return;
        emit(
          state.copyWith(
            status: FamilyChatStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _onPicker(
    FamilyChatLoadPicker event,
    Emitter<FamilyChatState> emit,
  ) async {
    final membersResult = await _repository.members();
    final childrenResult = await _repository.children();
    if (isClosed || emit.isDone) return;
    final members = membersResult.when(
      success: (value) => value,
      failure: (_) => const <FamilyMember>[],
    );
    final children = childrenResult.when(
      success: (value) => value,
      failure: (_) => const <ChildProfileDto>[],
    );
    if (members.isEmpty) {
      emit(
        state.copyWith(
          notice: 'No encontramos familiares disponibles para iniciar un chat.',
          noticeSeq: state.noticeSeq + 1,
          pickerReady: false,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        members: members,
        children: children,
        pickerReady: true,
        pickerSeq: state.pickerSeq + 1,
      ),
    );
  }

  Future<void> _onCreate(
    FamilyChatCreate event,
    Emitter<FamilyChatState> emit,
  ) async {
    final result = await _repository.create(
      childId: event.childId,
      participantUserId: event.participantUserId,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (conversation) => emit(
        state.copyWith(created: conversation, pickerReady: false),
      ),
      failure: (error) => emit(
        state.copyWith(
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }
}
