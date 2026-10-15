import 'dart:io';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../media/data/media_repository.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../data/kyc_repository.dart';

sealed class KycEvent {
  const KycEvent();
}

final class KycStarted extends KycEvent {
  const KycStarted();
}

final class KycSubmit extends KycEvent {
  const KycSubmit({
    required this.documentType,
    required this.documentNumber,
    required this.country,
    required this.frontPath,
    this.backPath,
    this.selfiePath,
    this.notes,
  });

  final String documentType;
  final String documentNumber;
  final String country;
  final String frontPath;
  final String? backPath;
  final String? selfiePath;
  final String? notes;
}

enum KycStatus { initial, loading, loaded, submitting, submitted, failure }

class KycState {
  const KycState({
    this.status = KycStatus.initial,
    this.kyc,
    this.profile,
    this.errorMessage,
    this.progressLabel,
    this.notice,
    this.noticeSeq = 0,
  });

  final KycStatus status;
  final KycSubmission? kyc;
  final UserProfile? profile;
  final String? errorMessage;
  final String? progressLabel;
  final String? notice;
  final int noticeSeq;

  bool get saving => status == KycStatus.submitting;

  KycState copyWith({
    KycStatus? status,
    KycSubmission? kyc,
    UserProfile? profile,
    String? errorMessage,
    String? progressLabel,
    String? notice,
    int? noticeSeq,
    bool clearError = false,
    bool clearProgress = false,
    bool clearKyc = false,
  }) {
    return KycState(
      status: status ?? this.status,
      kyc: clearKyc ? null : kyc ?? this.kyc,
      profile: profile ?? this.profile,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      progressLabel: clearProgress ? null : progressLabel ?? this.progressLabel,
      notice: notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
    );
  }
}

class KycBloc extends Bloc<KycEvent, KycState> {
  KycBloc(this._kyc, this._profile, this._media) : super(const KycState()) {
    on<KycStarted>(_onLoad);
    on<KycSubmit>(_onSubmit, transformer: droppable());
  }

  final KycRepository _kyc;
  final ProfileRepository _profile;
  final MediaRepository _media;

  Future<void> _onLoad(KycStarted event, Emitter<KycState> emit) async {
    emit(state.copyWith(status: KycStatus.loading, clearError: true));
    final kycResult = await _kyc.me();
    final profileResult = await _profile.getMe();
    if (isClosed || emit.isDone) return;
    final profile = profileResult.when(
      success: (value) => value,
      failure: (_) => null,
    );
    kycResult.when(
      success: (value) => emit(
        state.copyWith(
          status: KycStatus.loaded,
          kyc: value,
          profile: profile,
          clearKyc: value == null,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: KycStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          profile: profile,
        ),
      ),
    );
  }

  Future<void> _onSubmit(KycSubmit event, Emitter<KycState> emit) async {
    emit(
      state.copyWith(
        status: KycStatus.submitting,
        progressLabel: 'Preparando imágenes…',
      ),
    );
    try {
      emit(state.copyWith(progressLabel: 'Subiendo frente…'));
      final frontId = await _upload(event.frontPath, 'frente');
      if (frontId == null) {
        throw Exception('No pudimos subir el frente del documento.');
      }
      int? backId;
      int? selfieId;
      if (event.backPath != null) {
        emit(state.copyWith(progressLabel: 'Subiendo reverso…'));
        backId = await _upload(event.backPath!, 'reverso');
      }
      if (isClosed || emit.isDone) return;
      if (event.selfiePath != null) {
        emit(state.copyWith(progressLabel: 'Subiendo selfie…'));
        selfieId = await _upload(event.selfiePath!, 'selfie');
      }
      if (isClosed || emit.isDone) return;
      emit(state.copyWith(progressLabel: 'Registrando verificación…'));
      final result = await _kyc
          .submit(
            documentType: event.documentType,
            documentNumber: event.documentNumber,
            country: event.country,
            frontDocumentMediaId: frontId,
            backDocumentMediaId: backId,
            selfieMediaId: selfieId,
            notes: event.notes,
          )
          .timeout(
            const Duration(seconds: 60),
            onTimeout: () => throw Exception(
              'El registro tardó demasiado. Intenta nuevamente.',
            ),
          );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (_) => emit(
          state.copyWith(
            status: KycStatus.submitted,
            clearProgress: true,
            notice: 'Documento enviado para verificación.',
            noticeSeq: state.noticeSeq + 1,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: KycStatus.loaded,
            clearProgress: true,
            notice: UserErrorMessage.from(error),
            noticeSeq: state.noticeSeq + 1,
          ),
        ),
      );
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          status: KycStatus.loaded,
          clearProgress: true,
          notice: UserErrorMessage.from(error),
          noticeSeq: state.noticeSeq + 1,
        ),
      );
    }
  }

  Future<int?> _upload(String path, String label) async {
    final file = File(path);
    final result = await _media
        .upload(path: path, fileName: file.uri.pathSegments.last)
        .timeout(
          const Duration(seconds: 90),
          onTimeout: () => throw Exception(
            'La subida de $label tardó demasiado. Revisa tu conexión.',
          ),
        );
    return result.when(
      success: (asset) => int.tryParse(asset.id),
      failure: (error) => throw error,
    );
  }
}
