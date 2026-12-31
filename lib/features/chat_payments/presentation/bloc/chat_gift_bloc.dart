import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/error_mapper.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/country/country_registration.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../data/chat_payments_remote_datasource.dart';

sealed class ChatGiftEvent {
  const ChatGiftEvent();
}

final class ChatGiftSend extends ChatGiftEvent {
  const ChatGiftSend({
    required this.amount,
    required this.giftType,
    required this.targetCiervoUserCode,
    this.chatConversationId,
    this.targetUserId,
    this.message,
  });

  final double amount;
  final String giftType;
  final String targetCiervoUserCode;
  final String? chatConversationId;
  final String? targetUserId;
  final String? message;
}

final class ChatGiftShareId extends ChatGiftEvent {
  const ChatGiftShareId({required this.conversationId, required this.code});

  final String conversationId;
  final String code;
}

class ChatGiftState {
  const ChatGiftState({
    this.sending = false,
    this.errorMessage,
    this.notice,
    this.resultSeq = 0,
    this.sent = false,
  });

  final bool sending;
  final String? errorMessage;
  final String? notice;
  final int resultSeq;
  final bool sent;

  ChatGiftState copyWith({
    bool? sending,
    String? errorMessage,
    String? notice,
    int? resultSeq,
    bool? sent,
    bool clearError = false,
  }) => ChatGiftState(
    sending: sending ?? this.sending,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    notice: notice ?? this.notice,
    resultSeq: resultSeq ?? this.resultSeq,
    sent: sent ?? this.sent,
  );
}

class ChatGiftBloc extends Bloc<ChatGiftEvent, ChatGiftState> {
  ChatGiftBloc(this._payments, this._chat) : super(const ChatGiftState()) {
    on<ChatGiftSend>(_onSend, transformer: droppable());
    on<ChatGiftShareId>(_onShareId, transformer: droppable());
  }

  final ChatPaymentsRemoteDataSource _payments;
  final ChatRepository _chat;

  Future<void> _onSend(ChatGiftSend event, Emitter<ChatGiftState> emit) async {
    emit(state.copyWith(sending: true, sent: false, clearError: true));
    try {
      await _payments.sendGift(
        chatConversationId: event.chatConversationId,
        targetCiervoUserCode: event.targetCiervoUserCode,
        targetUserId: event.targetUserId,
        amount: event.amount,
        giftType: event.giftType,
        message: event.message,
        currency: CountryRegistration.currencyForCountry(CountryRegistration.defaultCountryCode()),
      );
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          sending: false,
          sent: true,
          notice: 'Regalo enviado correctamente.',
          resultSeq: state.resultSeq + 1,
        ),
      );
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          sending: false,
          errorMessage: UserErrorMessage.from(ErrorMapper.fromObject(error)),
          resultSeq: state.resultSeq + 1,
        ),
      );
    }
  }

  Future<void> _onShareId(
    ChatGiftShareId event,
    Emitter<ChatGiftState> emit,
  ) async {
    final result = await _chat.sendText(
      event.conversationId,
      'Mi CIERVO ID es ${event.code}. Escanea mi QR o úsalo para enviarme un regalo.',
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          notice: 'Tu CIERVO ID fue enviado al chat.',
          resultSeq: state.resultSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          errorMessage: UserErrorMessage.from(error),
          resultSeq: state.resultSeq + 1,
        ),
      ),
    );
  }
}
