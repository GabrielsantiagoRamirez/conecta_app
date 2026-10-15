import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../family_payments/data/dtos/family_payment_dtos.dart';
import '../../../family_payments/domain/entities/family_payment_record.dart';
import '../../../kid_me/data/kid_me_repository.dart';

sealed class KidNfcPayEvent {
  const KidNfcPayEvent();
}

final class KidNfcPayStarted extends KidNfcPayEvent {
  const KidNfcPayStarted({required this.businessId});

  final String businessId;
}

final class KidNfcPayCreate extends KidNfcPayEvent {
  const KidNfcPayCreate(this.amount);

  final double amount;
}

final class KidNfcPayClearInsufficient extends KidNfcPayEvent {
  const KidNfcPayClearInsufficient();
}

final class KidNfcPayPoll extends KidNfcPayEvent {
  const KidNfcPayPoll();
}

enum KidNfcPayStatus { idle, creating, active, paid, expired, failure }

class KidNfcPayState {
  const KidNfcPayState({
    this.status = KidNfcPayStatus.idle,
    this.session,
    this.errorMessage,
    this.offerPayForMe = false,
    this.paidMessage,
    this.paymentDetail,
    this.businessId = '',
  });

  final KidNfcPayStatus status;
  final Map<String, dynamic>? session;
  final String? errorMessage;
  final bool offerPayForMe;
  final String? paidMessage;
  final FamilyPaymentDetail? paymentDetail;
  final String businessId;

  int? get sessionId {
    final raw = session?['id'] ?? session?['sessionId'];
    if (raw is int) return raw;
    return int.tryParse('$raw');
  }

  String get qrToken {
    final payload = session?['nfcPayload'];
    if (payload is Map) {
      final token = payload['t'] ?? payload['token'];
      if (token != null && '$token'.isNotEmpty) return '$token';
    }
    final sessionToken = session?['token'] ?? session?['qrPayload'];
    if (sessionToken != null && '$sessionToken'.isNotEmpty) {
      return '$sessionToken';
    }
    return '';
  }

  String get sessionStatus =>
      '${session?['status'] ?? session?['sessionStatus'] ?? ''}'.toLowerCase();

  KidNfcPayState copyWith({
    KidNfcPayStatus? status,
    Map<String, dynamic>? session,
    String? errorMessage,
    bool? offerPayForMe,
    String? paidMessage,
    FamilyPaymentDetail? paymentDetail,
    String? businessId,
    bool clearError = false,
    bool clearPaid = false,
  }) {
    return KidNfcPayState(
      status: status ?? this.status,
      session: session ?? this.session,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      offerPayForMe: offerPayForMe ?? this.offerPayForMe,
      paidMessage: clearPaid ? null : paidMessage ?? this.paidMessage,
      paymentDetail: paymentDetail ?? this.paymentDetail,
      businessId: businessId ?? this.businessId,
    );
  }
}

class KidNfcPayBloc extends Bloc<KidNfcPayEvent, KidNfcPayState> {
  KidNfcPayBloc(this._repository) : super(const KidNfcPayState()) {
    on<KidNfcPayStarted>(
      (event, emit) => emit(state.copyWith(businessId: event.businessId)),
    );
    on<KidNfcPayCreate>(_onCreate, transformer: droppable());
    on<KidNfcPayClearInsufficient>(
      (event, emit) => emit(state.copyWith(offerPayForMe: false)),
    );
    on<KidNfcPayPoll>(_onPoll, transformer: droppable());
  }

  final KidMeRepository _repository;
  Timer? _pollTimer;

  @override
  Future<void> close() {
    _pollTimer?.cancel();
    return super.close();
  }

  Future<void> _onCreate(
    KidNfcPayCreate event,
    Emitter<KidNfcPayState> emit,
  ) async {
    emit(
      state.copyWith(
        status: KidNfcPayStatus.creating,
        clearError: true,
        offerPayForMe: false,
      ),
    );
    final result = await _repository.createNfcSession(
      businessId: state.businessId,
      amount: event.amount,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (session) {
        emit(state.copyWith(status: KidNfcPayStatus.active, session: session));
        _startPolling();
      },
      failure: (error) {
        final message = UserErrorMessage.from(error);
        final lower = message.toLowerCase();
        emit(
          state.copyWith(
            status: KidNfcPayStatus.failure,
            errorMessage: message,
            offerPayForMe:
                lower.contains('saldo') ||
                lower.contains('insufficient') ||
                lower.contains('fondos'),
          ),
        );
      },
    );
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!isClosed) add(const KidNfcPayPoll());
    });
  }

  Future<void> _onPoll(
    KidNfcPayPoll event,
    Emitter<KidNfcPayState> emit,
  ) async {
    final id = state.sessionId;
    if (id == null) return;
    final result = await _repository.nfcSession(id);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (session) {
        final status = '${session['status'] ?? session['sessionStatus'] ?? ''}'
            .toLowerCase();
        if (status.contains('used') ||
            status.contains('completed') ||
            status.contains('paid')) {
          _pollTimer?.cancel();
          final payment = session['payment'];
          FamilyPaymentDetail? detail;
          String? message;
          if (payment is Map) {
            detail = FamilyPaymentRecordDto.fromJson(
              Map<String, dynamic>.from(payment),
            ).toDetailDomain();
          } else {
            message =
                (session['usedParentCard'] == true ||
                    session['parentCardUsed'] == true)
                ? 'Pago autorizado por tu tutor'
                : 'Pago realizado';
          }
          emit(
            state.copyWith(
              status: KidNfcPayStatus.paid,
              session: session,
              paymentDetail: detail,
              paidMessage: message,
            ),
          );
        } else if (status.contains('cancel') || status.contains('expir')) {
          _pollTimer?.cancel();
          emit(
            state.copyWith(
              status: KidNfcPayStatus.expired,
              session: session,
              paidMessage: 'La sesión NFC expiró.',
            ),
          );
        } else {
          emit(state.copyWith(session: session));
        }
      },
      failure: (_) {},
    );
  }
}
