import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/error_mapper.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/country/country_registration.dart';
import '../../data/chat_payments_remote_datasource.dart';

sealed class ChatPayEvent {
  const ChatPayEvent();
}

final class ChatPaySubmit extends ChatPayEvent {
  const ChatPaySubmit({
    required this.amount,
    required this.description,
    this.chatConversationId,
    this.targetCiervoUserCode,
    this.targetUserId,
    this.businessId,
  });

  final double amount;
  final String description;
  final String? chatConversationId;
  final String? targetCiervoUserCode;
  final String? targetUserId;
  final int? businessId;
}

class ChatPayState {
  const ChatPayState({
    this.paying = false,
    this.response,
    this.errorMessage,
    this.resultSeq = 0,
  });

  final bool paying;
  final Map<String, dynamic>? response;
  final String? errorMessage;
  final int resultSeq;

  ChatPayState copyWith({
    bool? paying,
    Map<String, dynamic>? response,
    String? errorMessage,
    int? resultSeq,
    bool clearResponse = false,
    bool clearError = false,
  }) => ChatPayState(
    paying: paying ?? this.paying,
    response: clearResponse ? null : response ?? this.response,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    resultSeq: resultSeq ?? this.resultSeq,
  );
}

class ChatPayBloc extends Bloc<ChatPayEvent, ChatPayState> {
  ChatPayBloc(this._payments) : super(const ChatPayState()) {
    on<ChatPaySubmit>(_onSubmit, transformer: droppable());
  }

  final ChatPaymentsRemoteDataSource _payments;

  Future<void> _onSubmit(ChatPaySubmit event, Emitter<ChatPayState> emit) async {
    emit(state.copyWith(paying: true, clearError: true, clearResponse: true));
    try {
      final response = await _payments.pay(
        chatConversationId: event.chatConversationId,
        targetCiervoUserCode: event.targetCiervoUserCode,
        targetUserId: event.targetUserId,
        businessId: event.businessId,
        amount: event.amount,
        description: event.description,
        currency: CountryRegistration.currencyForCountry(CountryRegistration.defaultCountryCode()),
      );
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          paying: false,
          response: response,
          resultSeq: state.resultSeq + 1,
        ),
      );
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          paying: false,
          errorMessage: UserErrorMessage.from(ErrorMapper.fromObject(error)),
          resultSeq: state.resultSeq + 1,
        ),
      );
    }
  }
}
