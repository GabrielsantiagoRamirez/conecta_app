import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../kid_me/domain/entities/kid_me_profile.dart';

sealed class KidProfileEvent {
  const KidProfileEvent();
}

final class KidProfileStarted extends KidProfileEvent {
  const KidProfileStarted();
}

final class KidProfileUploadPhoto extends KidProfileEvent {
  const KidProfileUploadPhoto({required this.path, required this.fileName});

  final String path;
  final String fileName;
}

final class KidProfileUpdateNickname extends KidProfileEvent {
  const KidProfileUpdateNickname(this.displayName);

  final String displayName;
}

final class KidProfileLogout extends KidProfileEvent {
  const KidProfileLogout();
}

enum KidProfileStatus { initial, loading, loaded, failure }

class KidProfileState {
  const KidProfileState({
    this.status = KidProfileStatus.initial,
    this.profile,
    this.errorMessage,
    this.uploadingPhoto = false,
    this.savingNickname = false,
    this.notice,
    this.noticeSeq = 0,
  });

  final KidProfileStatus status;
  final KidMeProfile? profile;
  final String? errorMessage;
  final bool uploadingPhoto;
  final bool savingNickname;
  final String? notice;
  final int noticeSeq;

  KidProfileState copyWith({
    KidProfileStatus? status,
    KidMeProfile? profile,
    String? errorMessage,
    bool? uploadingPhoto,
    bool? savingNickname,
    String? notice,
    int? noticeSeq,
    bool clearError = false,
    bool clearNotice = false,
  }) {
    return KidProfileState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      uploadingPhoto: uploadingPhoto ?? this.uploadingPhoto,
      savingNickname: savingNickname ?? this.savingNickname,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class KidProfileBloc extends Bloc<KidProfileEvent, KidProfileState> {
  KidProfileBloc(this._repository, this._auth) : super(const KidProfileState()) {
    on<KidProfileStarted>(_onLoad);
    on<KidProfileUploadPhoto>(_onPhoto, transformer: droppable());
    on<KidProfileUpdateNickname>(_onNickname, transformer: droppable());
    on<KidProfileLogout>(_onLogout, transformer: droppable());
  }

  final KidMeRepository _repository;
  final AuthRepository _auth;

  Future<void> _onLoad(
    KidProfileStarted event,
    Emitter<KidProfileState> emit,
  ) async {
    emit(state.copyWith(status: KidProfileStatus.loading, clearError: true));
    final result = await _repository.profile();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (data) => emit(
        state.copyWith(status: KidProfileStatus.loaded, profile: data),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: KidProfileStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onPhoto(
    KidProfileUploadPhoto event,
    Emitter<KidProfileState> emit,
  ) async {
    emit(state.copyWith(uploadingPhoto: true));
    final result = await _repository.uploadPhoto(
      path: event.path,
      fileName: event.fileName,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (data) {
        final url = DisplayFormatters.safeText(
          data['photoUrl'] ?? data['imageUrl'],
        );
        final current = state.profile;
        emit(
          state.copyWith(
            uploadingPhoto: false,
            profile: current != null && url.isNotEmpty
                ? KidMeProfile(
                    firstName: current.firstName,
                    lastName: current.lastName,
                    displayName: current.displayName,
                    nickname: current.nickname,
                    username: current.username,
                    ciervoUserCode: current.ciervoUserCode,
                    role: current.role,
                    roleLabel: current.roleLabel,
                    photoUrl: url,
                    familyName: current.familyName,
                    countryCode: current.countryCode,
                    childProfileId: current.childProfileId,
                    guardians: current.guardians,
                  )
                : current,
            notice: 'Foto actualizada.',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          uploadingPhoto: false,
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      ),
    );
  }

  Future<void> _onNickname(
    KidProfileUpdateNickname event,
    Emitter<KidProfileState> emit,
  ) async {
    emit(state.copyWith(savingNickname: true));
    final result = await _repository.updateDisplayName(event.displayName);
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (_) async {
        emit(
          state.copyWith(
            savingNickname: false,
            notice: 'Apodo guardado.',
            noticeSeq: state.noticeSeq + 1,
          ),
        );
        add(const KidProfileStarted());
      },
      failure: (error) async {
        emit(
          state.copyWith(
            savingNickname: false,
            notice: UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        );
      },
    );
  }

  Future<void> _onLogout(
    KidProfileLogout event,
    Emitter<KidProfileState> emit,
  ) async {
    await _auth.logout();
  }
}

KidProfileBloc createKidProfileBloc() =>
    KidProfileBloc(getIt<KidMeRepository>(), getIt<AuthRepository>());
