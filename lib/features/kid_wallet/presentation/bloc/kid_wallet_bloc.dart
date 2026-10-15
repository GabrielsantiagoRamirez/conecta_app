import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/device/device_installation_service.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../kid_me/domain/entities/kid_me_profile.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';

sealed class KidWalletEvent {
  const KidWalletEvent();
}

final class KidWalletStarted extends KidWalletEvent {
  const KidWalletStarted();
}

final class KidWalletToggleIds extends KidWalletEvent {
  const KidWalletToggleIds();
}

enum KidWalletStatus { initial, loading, loaded, failure }

class KidWalletState {
  const KidWalletState({
    this.status = KidWalletStatus.initial,
    this.wallet,
    this.profile,
    this.typedName,
    this.nfcStatus,
    this.deviceId,
    this.firebaseUid,
    this.showRegistrationIds = false,
    this.errorMessage,
  });

  final KidWalletStatus status;
  final Map<String, dynamic>? wallet;
  final KidMeProfile? profile;
  final String? typedName;
  final KidNfcStatus? nfcStatus;
  final String? deviceId;
  final String? firebaseUid;
  final bool showRegistrationIds;
  final String? errorMessage;

  KidWalletState copyWith({
    KidWalletStatus? status,
    Map<String, dynamic>? wallet,
    KidMeProfile? profile,
    String? typedName,
    KidNfcStatus? nfcStatus,
    String? deviceId,
    String? firebaseUid,
    bool? showRegistrationIds,
    String? errorMessage,
    bool clearError = false,
    bool clearProfile = false,
  }) {
    return KidWalletState(
      status: status ?? this.status,
      wallet: wallet ?? this.wallet,
      profile: clearProfile ? null : profile ?? this.profile,
      typedName: typedName ?? this.typedName,
      nfcStatus: nfcStatus ?? this.nfcStatus,
      deviceId: deviceId ?? this.deviceId,
      firebaseUid: firebaseUid ?? this.firebaseUid,
      showRegistrationIds: showRegistrationIds ?? this.showRegistrationIds,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class KidWalletBloc extends Bloc<KidWalletEvent, KidWalletState> {
  KidWalletBloc(this._repository, this._kidsRepository)
    : super(const KidWalletState()) {
    on<KidWalletStarted>(_onLoad);
    on<KidWalletToggleIds>(
      (event, emit) => emit(
        state.copyWith(showRegistrationIds: !state.showRegistrationIds),
      ),
    );
  }

  final KidMeRepository _repository;
  final KidsRepository _kidsRepository;

  Future<void> _onLoad(
    KidWalletStarted event,
    Emitter<KidWalletState> emit,
  ) async {
    emit(state.copyWith(status: KidWalletStatus.loading, clearError: true));
    final walletResult = await _repository.wallet();
    final profileResult = await _repository.profile();
    final typedSettingsResult = await _kidsRepository.settings();
    final typedProfileResult = await _kidsRepository.profile();
    final typedNfcResult = await _kidsRepository.nfcStatus();
    final deviceId = await getIt<DeviceInstallationService>().deviceId();
    final firebaseUid = FirebaseAuth.instance.currentUser?.uid;
    final legacySettingsResult = await _repository.settings();
    if (isClosed || emit.isDone) return;

    Map<String, dynamic>? settings;
    typedSettingsResult.when(
      success: (value) => settings = {
        'wallet': value.rawWallet,
        'spendingLimits': value.rawLimits,
        'schedule': value.rawSchedule,
        'categories': value.categories,
        'geofences': value.geofences,
      },
      failure: (_) {
        legacySettingsResult.when(
          success: (value) => settings = value,
          failure: (_) {},
        );
      },
    );

    var typedName = state.typedName;
    typedProfileResult.when(
      success: (value) => typedName = value.name,
      failure: (_) {},
    );
    KidNfcStatus? nfcStatus = state.nfcStatus;
    String? error;
    typedNfcResult.when(
      success: (value) => nfcStatus = value,
      failure: (failure) => error ??= UserErrorMessage.from(failure),
    );

    walletResult.when(
      success: (wallet) {
        final mergedWallet = Map<String, dynamic>.from(wallet);
        final settingsWallet = settings?['wallet'];
        if (settingsWallet is Map) {
          for (final entry in settingsWallet.entries) {
            mergedWallet.putIfAbsent('${entry.key}', () => entry.value);
          }
        }
        mergedWallet.putIfAbsent(
          'spendingLimits',
          () => settings?['spendingLimits'] ?? settings?['limits'],
        );
        mergedWallet.putIfAbsent(
          'securityStatus',
          () => settings?['securityStatus'] ?? settings?['shield'],
        );
        profileResult.when(
          success: (profile) => emit(
            state.copyWith(
              status: KidWalletStatus.loaded,
              wallet: mergedWallet,
              profile: profile,
              typedName: typedName,
              nfcStatus: nfcStatus,
              deviceId: deviceId,
              firebaseUid: firebaseUid,
              errorMessage: error,
              clearError: error == null,
            ),
          ),
          failure: (failure) => emit(
            state.copyWith(
              status: KidWalletStatus.loaded,
              wallet: mergedWallet,
              clearProfile: true,
              typedName: typedName,
              nfcStatus: nfcStatus,
              deviceId: deviceId,
              firebaseUid: firebaseUid,
              errorMessage: UserErrorMessage.from(failure),
            ),
          ),
        );
      },
      failure: (failure) => emit(
        state.copyWith(
          status: KidWalletStatus.failure,
          errorMessage: UserErrorMessage.from(failure),
          typedName: typedName,
          nfcStatus: nfcStatus,
          deviceId: deviceId,
          firebaseUid: firebaseUid,
        ),
      ),
    );
  }
}
