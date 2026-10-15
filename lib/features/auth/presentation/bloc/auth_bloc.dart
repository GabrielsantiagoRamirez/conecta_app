import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../domain/repositories/auth_repository.dart';
import '../cubit/auth_state.dart';
import 'auth_event.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._authRepository) : super(const AuthState()) {
    on<AuthLoginRequested>(_onLogin, transformer: droppable());
    on<AuthRegisterRequested>(_onRegister, transformer: droppable());
    on<AuthLookupAccount>(_onLookup, transformer: restartable());
    on<AuthSendEmailVerification>(_onSendEmailCode, transformer: droppable());
    on<AuthVerifyEmailCode>(_onVerifyEmailCode, transformer: droppable());
    on<AuthLogout>(_onLogout, transformer: droppable());
  }

  final AuthRepository _authRepository;

  Future<void> _onLogin(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(status: AuthSubmissionStatus.loading, clearError: true),
    );

    final result = await _authRepository.login(
      email: event.email,
      password: event.password,
    );
    if (isClosed) return;

    result.when(
      success: (_) => emit(
        state.copyWith(status: AuthSubmissionStatus.success, clearError: true),
      ),
      failure: (error) {
        if (event.emitFailure) {
          emit(
            state.copyWith(
              status: AuthSubmissionStatus.failure,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
        } else {
          emit(
            state.copyWith(status: AuthSubmissionStatus.idle, clearError: true),
          );
        }
      },
    );
  }

  Future<void> _onRegister(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(status: AuthSubmissionStatus.loading, clearError: true),
    );

    final result = await _authRepository.register(
      firstName: event.firstName,
      lastName: event.lastName,
      email: event.email,
      phone: event.phone,
      password: event.password,
      identityDocument: event.identityDocument,
      documentType: event.documentType,
      countryCode: event.countryCode,
    );
    if (isClosed) return;

    result.when(
      success: (_) => emit(
        state.copyWith(status: AuthSubmissionStatus.success, clearError: true),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: AuthSubmissionStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onLookup(
    AuthLookupAccount event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(lookupLoading: true, lookupFailed: false));
    final result = await _authRepository.lookupAccount(
      email: event.email,
      countryCode: event.countryCode,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (lookup) => emit(
        state.copyWith(
          lookupLoading: false,
          lookup: lookup,
          lookupFailed: false,
          lookupSeq: state.lookupSeq + 1,
        ),
      ),
      failure: (_) => emit(
        state.copyWith(
          lookupLoading: false,
          clearLookup: true,
          lookupFailed: true,
          lookupSeq: state.lookupSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onSendEmailCode(
    AuthSendEmailVerification event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(emailBusy: true, emailVerified: false, clearEmailMessage: true),
    );
    final result = await _authRepository.sendEmailVerificationCode(event.email);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          emailBusy: false,
          emailCodeSent: true,
          emailSuccess: true,
          emailMessage: 'Te enviamos un código a ${event.email}.',
          emailSeq: state.emailSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          emailBusy: false,
          emailSuccess: false,
          emailMessage: UserErrorMessage.from(error),
          emailSeq: state.emailSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onVerifyEmailCode(
    AuthVerifyEmailCode event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(emailBusy: true, emailVerified: false, clearEmailMessage: true),
    );
    final result = await _authRepository.verifyEmailCode(
      email: event.email,
      code: event.code,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          emailBusy: false,
          emailVerified: true,
          emailSuccess: true,
          emailMessage: 'Correo verificado. Ya puedes iniciar sesión.',
          emailSeq: state.emailSeq + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          emailBusy: false,
          emailVerified: false,
          emailSuccess: false,
          emailMessage: UserErrorMessage.from(error),
          emailSeq: state.emailSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onLogout(AuthLogout event, Emitter<AuthState> emit) async {
    await _authRepository.logout();
    if (!event.result.isCompleted) event.result.complete();
  }
}

Future<void> signOutWithAuthBloc() async {
  final bloc = AuthBloc(getIt<AuthRepository>());
  final event = AuthLogout();
  bloc.add(event);
  await event.result.future;
  await bloc.close();
}
