import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/session/auth_token_claims.dart';
import '../../../../core/session/session_manager.dart';
import '../../../identity/data/identity_trust_models.dart';
import '../../../identity/data/identity_trust_repository.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';

sealed class KidHomeEvent {
  const KidHomeEvent();
}

final class KidHomeStarted extends KidHomeEvent {
  const KidHomeStarted();
}

enum KidHomeStatus { initial, loading, loaded, failure }

class KidHomeState {
  const KidHomeState({
    this.status = KidHomeStatus.initial,
    this.home,
    this.security,
    this.clubAuth,
    this.errorMessage,
  });

  final KidHomeStatus status;
  final Map<String, dynamic>? home;
  final KidsShieldSecurityStatus? security;
  final KidsServiceAuthorization? clubAuth;
  final String? errorMessage;

  KidHomeState copyWith({
    KidHomeStatus? status,
    Map<String, dynamic>? home,
    KidsShieldSecurityStatus? security,
    KidsServiceAuthorization? clubAuth,
    String? errorMessage,
    bool clearError = false,
  }) {
    return KidHomeState(
      status: status ?? this.status,
      home: home ?? this.home,
      security: security ?? this.security,
      clubAuth: clubAuth ?? this.clubAuth,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class KidHomeBloc extends Bloc<KidHomeEvent, KidHomeState> {
  KidHomeBloc(this._repository, this._kids, this._trust)
    : super(const KidHomeState()) {
    on<KidHomeStarted>(_onLoad);
  }

  final KidMeRepository _repository;
  final KidsRepository _kids;
  final IdentityTrustRepository _trust;

  Future<void> _onLoad(KidHomeStarted event, Emitter<KidHomeState> emit) async {
    emit(state.copyWith(status: KidHomeStatus.loading, clearError: true));
    final result = await _repository.home();
    int? kidId;
    final token = await getIt<SessionManager>().accessToken();
    if (token != null && token.isNotEmpty) {
      kidId = AuthTokenClaims.fromJwt(token).childProfileId;
    }
    final security = await _kids.securityStatus(kidId: kidId);
    if (isClosed || emit.isDone) return;
    Map<String, dynamic>? home = state.home;
    String? error;
    result.when(
      success: (data) => home = data,
      failure: (failure) => error = UserErrorMessage.from(failure),
    );
    KidsShieldSecurityStatus? shield = state.security;
    security.when(
      success: (value) => shield = value,
      failure: (_) {},
    );
    final club = await _trust.kidsService();
    if (isClosed || emit.isDone) return;
    KidsServiceAuthorization? auth = state.clubAuth;
    club.when(
      success: (value) => auth = value,
      failure: (_) {},
    );
    emit(
      KidHomeState(
        status: error == null ? KidHomeStatus.loaded : KidHomeStatus.failure,
        home: home,
        security: shield,
        clubAuth: auth,
        errorMessage: error,
      ),
    );
  }
}
