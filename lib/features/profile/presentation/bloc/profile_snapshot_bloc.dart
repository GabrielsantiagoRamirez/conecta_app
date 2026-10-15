import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';

sealed class ProfileSnapshotEvent {
  const ProfileSnapshotEvent();
}

final class ProfileSnapshotLoad extends ProfileSnapshotEvent {
  const ProfileSnapshotLoad();
}

class ProfileSnapshotState {
  const ProfileSnapshotState({this.profile, this.loaded = false});

  final UserProfile? profile;
  final bool loaded;

  String? get countryCode {
    final value = (profile?.countryCode ?? '').trim();
    return value.isEmpty ? null : value;
  }

  String get displayFirstName {
    final current = profile;
    if (current == null) return 'Usuario';
    if (current.firstName.isNotEmpty) return current.firstName;
    return current.fullName.split(' ').first;
  }

  ProfileSnapshotState copyWith({UserProfile? profile, bool? loaded}) {
    return ProfileSnapshotState(
      profile: profile ?? this.profile,
      loaded: loaded ?? this.loaded,
    );
  }
}

class ProfileSnapshotBloc
    extends Bloc<ProfileSnapshotEvent, ProfileSnapshotState> {
  ProfileSnapshotBloc(this._repository) : super(const ProfileSnapshotState()) {
    on<ProfileSnapshotLoad>(_onLoad);
  }

  final ProfileRepository _repository;

  Future<void> _onLoad(
    ProfileSnapshotLoad event,
    Emitter<ProfileSnapshotState> emit,
  ) async {
    final result = await _repository.getMe();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (profile) =>
          emit(state.copyWith(profile: profile, loaded: true)),
      failure: (_) => emit(state.copyWith(loaded: true)),
    );
  }
}
