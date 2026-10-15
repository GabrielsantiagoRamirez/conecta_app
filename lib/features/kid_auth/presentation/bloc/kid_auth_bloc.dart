import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/device/device_installation_service.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/firebase/firebase_auth_service.dart';
import '../../../../core/version/app_version_service.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';

sealed class KidAuthEvent {
  const KidAuthEvent();
}

final class KidAuthStarted extends KidAuthEvent {
  const KidAuthStarted();
}

final class KidAuthLoginPin extends KidAuthEvent {
  const KidAuthLoginPin({required this.username, required this.pin});

  final String username;
  final String pin;
}

final class KidAuthLoginFirebase extends KidAuthEvent {
  const KidAuthLoginFirebase({this.email, this.password});

  final String? email;
  final String? password;
}

final class KidAuthClearNotice extends KidAuthEvent {
  const KidAuthClearNotice();
}

enum KidAuthStatus { idle, submitting, authenticated, failure }

class KidAuthState {
  const KidAuthState({
    this.status = KidAuthStatus.idle,
    this.errorMessage,
    this.deviceRegistration,
    this.noticeSeq = 0,
  });

  final KidAuthStatus status;
  final String? errorMessage;
  final KidDeviceRegistrationNotice? deviceRegistration;
  final int noticeSeq;

  bool get submitting => status == KidAuthStatus.submitting;

  KidAuthState copyWith({
    KidAuthStatus? status,
    String? errorMessage,
    KidDeviceRegistrationNotice? deviceRegistration,
    int? noticeSeq,
    bool clearError = false,
    bool clearDevice = false,
  }) {
    return KidAuthState(
      status: status ?? this.status,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      deviceRegistration: clearDevice
          ? null
          : deviceRegistration ?? this.deviceRegistration,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class KidDeviceRegistrationNotice {
  const KidDeviceRegistrationNotice({
    required this.message,
    required this.registrationText,
  });

  final String message;
  final String registrationText;
}

class KidAuthBloc extends Bloc<KidAuthEvent, KidAuthState> {
  KidAuthBloc(this._repository) : super(const KidAuthState()) {
    on<KidAuthStarted>((_, _) {});
    on<KidAuthLoginPin>(_onPin, transformer: droppable());
    on<KidAuthLoginFirebase>(_onFirebase, transformer: droppable());
    on<KidAuthClearNotice>(
      (event, emit) => emit(state.copyWith(clearError: true, clearDevice: true)),
    );
  }

  final KidsAuthRepository _repository;

  Future<void> _onPin(
    KidAuthLoginPin event,
    Emitter<KidAuthState> emit,
  ) async {
    emit(state.copyWith(status: KidAuthStatus.submitting, clearError: true));
    final installation = getIt<DeviceInstallationService>();
    final result = await _repository.login(
      KidPinLoginCommand(
        username: event.username,
        pin: event.pin,
        deviceId: await installation.deviceId(),
        platform: installation.platform,
        appVersion: await getIt<AppVersionService>().version(),
      ),
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(state.copyWith(status: KidAuthStatus.authenticated)),
      failure: (error) => emit(
        state.copyWith(
          status: KidAuthStatus.failure,
          errorMessage: kidAuthError(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onFirebase(
    KidAuthLoginFirebase event,
    Emitter<KidAuthState> emit,
  ) async {
    emit(state.copyWith(status: KidAuthStatus.submitting, clearError: true, clearDevice: true));
    final firebase = getIt<FirebaseAuthService>();
    try {
      final email = event.email;
      final password = event.password;
      if (email != null && password != null) {
        await firebase.signInWithEmail(email: email, password: password);
      }
      final installation = getIt<DeviceInstallationService>();
      final deviceId = await installation.deviceId();
      final result = await _repository.login(
        KidFirebaseLoginCommand(
          firebaseIdToken: await firebase.freshIdToken(),
          deviceId: deviceId,
          platform: installation.platform,
          appVersion: await getIt<AppVersionService>().version(),
        ),
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (_) =>
            emit(state.copyWith(status: KidAuthStatus.authenticated)),
        failure: (error) {
          if (isDeviceRegistrationError(error)) {
            final uid = firebase.currentUser?.uid.trim();
            emit(
              state.copyWith(
                status: KidAuthStatus.failure,
                deviceRegistration: KidDeviceRegistrationNotice(
                  message: kidAuthError(error),
                  registrationText: [
                    if (uid != null && uid.isNotEmpty) 'Firebase UID: $uid',
                    'Device ID: $deviceId',
                  ].join('\n'),
                ),
                noticeSeq: state.noticeSeq + 1,
              ),
            );
            return;
          }
          emit(
            state.copyWith(
              status: KidAuthStatus.failure,
              errorMessage: kidAuthError(error),
              noticeSeq: state.noticeSeq + 1,
            ),
          );
        },
      );
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          status: KidAuthStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      );
    }
  }
}

String kidAuthError(Object error) {
  if (error is AppException) {
    final source = '${error.code} ${error.message}'.toUpperCase();
    if (source.contains('PENDING')) {
      return 'Este dispositivo está pendiente de aprobación del tutor.';
    }
    if (source.contains('REVOKED')) {
      return 'El tutor revocó este dispositivo. Solicita un nuevo registro.';
    }
    if (source.contains('DEVICE') &&
        (source.contains('APPROV') || source.contains('AUTHORIZED'))) {
      return 'Este dispositivo todavía no está aprobado por el tutor.';
    }
  }
  return UserErrorMessage.from(error);
}

bool isDeviceRegistrationError(Object error) {
  if (error is! AppException) return false;
  final source = '${error.code} ${error.message}'.toUpperCase();
  return source.contains('DEVICE') &&
          (source.contains('PENDING') ||
              source.contains('APPROV') ||
              source.contains('AUTHORIZED') ||
              source.contains('REGISTER')) ||
      source.contains('REVOKED');
}
