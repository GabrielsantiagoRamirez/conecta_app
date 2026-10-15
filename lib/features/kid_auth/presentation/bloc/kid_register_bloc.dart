import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/session/session_manager.dart';
import '../../data/repositories/kid_auth_repository_impl.dart';
import '../../domain/entities/kid_registration.dart';

sealed class KidRegisterEvent {
  const KidRegisterEvent();
}

final class KidRegisterStarted extends KidRegisterEvent {
  const KidRegisterStarted();
}

final class KidRegisterVerifyGuardian extends KidRegisterEvent {
  const KidRegisterVerifyGuardian({
    required this.guardianEmail,
    required this.guardianCiervoCode,
  });

  final String guardianEmail;
  final String guardianCiervoCode;
}

final class KidRegisterSubmit extends KidRegisterEvent {
  const KidRegisterSubmit(this.request);

  final KidSelfRegisterRequest request;
}

enum KidRegisterStatus { idle, submitting, verified, registered, failure }

class KidRegisterState {
  const KidRegisterState({
    this.status = KidRegisterStatus.idle,
    this.guardian,
    this.errorMessage,
    this.noticeSeq = 0,
  });

  final KidRegisterStatus status;
  final GuardianVerifyResult? guardian;
  final String? errorMessage;
  final int noticeSeq;

  bool get submitting => status == KidRegisterStatus.submitting;

  KidRegisterState copyWith({
    KidRegisterStatus? status,
    GuardianVerifyResult? guardian,
    String? errorMessage,
    int? noticeSeq,
    bool clearError = false,
  }) {
    return KidRegisterState(
      status: status ?? this.status,
      guardian: guardian ?? this.guardian,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class KidRegisterBloc extends Bloc<KidRegisterEvent, KidRegisterState> {
  KidRegisterBloc(this._repository) : super(const KidRegisterState()) {
    on<KidRegisterStarted>((_, _) {});
    on<KidRegisterVerifyGuardian>(_onVerify, transformer: droppable());
    on<KidRegisterSubmit>(_onSubmit, transformer: droppable());
  }

  final KidAuthRepository _repository;

  Future<void> _onVerify(
    KidRegisterVerifyGuardian event,
    Emitter<KidRegisterState> emit,
  ) async {
    emit(
      state.copyWith(status: KidRegisterStatus.submitting, clearError: true),
    );
    final result = await _repository.verifyGuardian(
      guardianEmail: event.guardianEmail,
      guardianCiervoCode: event.guardianCiervoCode,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (verified) => emit(
        state.copyWith(
          status: KidRegisterStatus.verified,
          guardian: verified,
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: KidRegisterStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onSubmit(
    KidRegisterSubmit event,
    Emitter<KidRegisterState> emit,
  ) async {
    emit(
      state.copyWith(status: KidRegisterStatus.submitting, clearError: true),
    );
    final result = await _repository.registerKid(event.request);
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (session) async {
        await getIt<SessionManager>().saveTokens(session.tokens);
        if (isClosed || emit.isDone) return;
        emit(state.copyWith(status: KidRegisterStatus.registered));
      },
      failure: (error) async {
        emit(
          state.copyWith(
            status: KidRegisterStatus.failure,
            errorMessage: UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
    );
  }
}
