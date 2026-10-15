import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../data/ciervo_ai_repository.dart';
import '../../domain/ciervo_ai_models.dart';

sealed class CiervoAiEvent {
  const CiervoAiEvent();
}

final class CiervoAiStarted extends CiervoAiEvent {
  const CiervoAiStarted({this.silent = false});

  final bool silent;
}

final class CiervoAiSetAgent extends CiervoAiEvent {
  const CiervoAiSetAgent(this.agent);

  final String agent;
}

final class CiervoAiCheckout extends CiervoAiEvent {
  const CiervoAiCheckout();
}

final class CiervoAiSend extends CiervoAiEvent {
  const CiervoAiSend({required this.message, this.city});

  final String message;
  final String? city;
}

enum CiervoAiStatusKind { initial, loading, ready, failure }

class CiervoAiState {
  const CiervoAiState({
    this.status = CiervoAiStatusKind.initial,
    this.access,
    this.messages = const [],
    this.errorMessage,
    this.sending = false,
    this.checkingOut = false,
    this.agent = 'core',
    this.checkoutUrl,
    this.notice,
    this.noticeSeq = 0,
    this.paywall = false,
  });

  final CiervoAiStatusKind status;
  final CiervoAiStatus? access;
  final List<CiervoAiMessage> messages;
  final String? errorMessage;
  final bool sending;
  final bool checkingOut;
  final String agent;
  final String? checkoutUrl;
  final String? notice;
  final int noticeSeq;
  final bool paywall;

  CiervoAiState copyWith({
    CiervoAiStatusKind? status,
    CiervoAiStatus? access,
    List<CiervoAiMessage>? messages,
    String? errorMessage,
    bool? sending,
    bool? checkingOut,
    String? agent,
    String? checkoutUrl,
    String? notice,
    int? noticeSeq,
    bool? paywall,
    bool clearError = false,
    bool clearCheckout = false,
    bool clearNotice = false,
  }) {
    return CiervoAiState(
      status: status ?? this.status,
      access: access ?? this.access,
      messages: messages ?? this.messages,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      sending: sending ?? this.sending,
      checkingOut: checkingOut ?? this.checkingOut,
      agent: agent ?? this.agent,
      checkoutUrl: clearCheckout ? null : checkoutUrl ?? this.checkoutUrl,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
      paywall: paywall ?? this.paywall,
    );
  }
}

class CiervoAiBloc extends Bloc<CiervoAiEvent, CiervoAiState> {
  CiervoAiBloc(this._repository) : super(const CiervoAiState()) {
    on<CiervoAiStarted>(_onLoad);
    on<CiervoAiSetAgent>(
      (event, emit) => emit(state.copyWith(agent: event.agent)),
    );
    on<CiervoAiCheckout>(_onCheckout, transformer: droppable());
    on<CiervoAiSend>(_onSend, transformer: droppable());
  }

  final CiervoAiRepository _repository;

  Future<void> _onLoad(
    CiervoAiStarted event,
    Emitter<CiervoAiState> emit,
  ) async {
    if (!event.silent) {
      emit(state.copyWith(status: CiervoAiStatusKind.loading, clearError: true));
    }
    final result = await _repository.status();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (status) => emit(
        state.copyWith(status: CiervoAiStatusKind.ready, access: status, clearError: true),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: event.silent && state.access != null
              ? state.status
              : CiervoAiStatusKind.failure,
          errorMessage: event.silent ? state.errorMessage : UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onCheckout(
    CiervoAiCheckout event,
    Emitter<CiervoAiState> emit,
  ) async {
    if (state.checkingOut) return;
    emit(state.copyWith(checkingOut: true, clearCheckout: true, paywall: false));
    final result = await _repository.checkout();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (checkout) {
        if (checkout.checkoutUrl.isEmpty) {
          emit(
            state.copyWith(
              checkingOut: false,
              notice: 'No recibimos el link de Mercado Pago.',
              noticeSeq: state.noticeSeq + 1,
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            checkingOut: false,
            checkoutUrl: checkout.checkoutUrl,
            notice:
                'Cuando termines el pago, vuelve aquí. Activamos el acceso al confirmar Mercado Pago.',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
        add(const CiervoAiStarted(silent: true));
      },
      failure: (error) {
        final mapped = error is AppException ? error : null;
        final conflict =
            mapped?.statusCode == 409 &&
            (mapped?.message.toLowerCase().contains('conflicto') ?? false);
        emit(
          state.copyWith(
            checkingOut: false,
            notice: conflict
                ? 'No pudimos crear el cobro de Ciervo AI. El servidor necesita una actualización; intenta de nuevo en unos minutos.'
                : UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
    );
  }

  Future<void> _onSend(CiervoAiSend event, Emitter<CiervoAiState> emit) async {
    final text = event.message.trim();
    final access = state.access;
    if (text.isEmpty || state.sending || access == null) return;
    if (!access.hasAccess) {
      add(const CiervoAiCheckout());
      return;
    }
    emit(
      state.copyWith(
        sending: true,
        messages: [
          ...state.messages,
          CiervoAiMessage(text: text, isMine: true),
        ],
      ),
    );
    final city = event.city?.trim();
    final result = await _repository.chat(
      message: text,
      agent: state.agent,
      contextJson: city == null || city.isEmpty ? null : '{"city":"$city"}',
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (reply) => emit(
        state.copyWith(
          sending: false,
          access: access.copyWith(tokensRemainingToday: reply.tokensRemainingToday),
          messages: [
            ...state.messages,
            CiervoAiMessage(
              text: reply.reply.isEmpty
                  ? 'Tengo un plan, pero necesito que lo confirmes tú en Ciervo.'
                  : reply.reply,
              isMine: false,
              actions: reply.proposedActions,
            ),
          ],
        ),
      ),
      failure: (error) {
        if (_isPaywall(error)) {
          emit(state.copyWith(sending: false, paywall: true));
          add(const CiervoAiCheckout());
          return;
        }
        emit(
          state.copyWith(
            sending: false,
            notice: UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
    );
  }

  bool _isPaywall(Object error) {
    if (error is! AppException) return false;
    final code = error.code?.toUpperCase();
    final message = error.message.toLowerCase();
    if (message.contains('cupo diario') || message.contains('10.000')) {
      return false;
    }
    return code == 'AI_PAYWALL' || message.contains('mercado pago');
  }
}
