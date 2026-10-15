import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/service_locator.dart';
import '../../core/kids/selected_kid_context.dart';
import '../../core/result/result.dart';
import '../../core/session/auth_token_claims.dart';
import '../../core/session/session_manager.dart';
import '../../features/kid_me/data/kid_me_repository.dart';
import '../../features/profile/domain/repositories/profile_repository.dart';
import '../../features/wallet/domain/entities/ciervo_wallet_identity.dart';
import '../../features/wallet/domain/repositories/wallet_repository.dart';

sealed class CiervoSessionIdentityEvent {
  const CiervoSessionIdentityEvent();
}

final class CiervoSessionIdentityLoad extends CiervoSessionIdentityEvent {
  const CiervoSessionIdentityLoad();
}

final class CiervoWalletIdentityLoad extends CiervoSessionIdentityEvent {
  const CiervoWalletIdentityLoad();
}

class CiervoSessionIdentityState {
  const CiervoSessionIdentityState({
    this.loaded = false,
    this.code,
    this.username,
    this.qrPayload,
    this.userId,
    this.kidLabel,
  });

  final bool loaded;
  final String? code;
  final String? username;
  final String? qrPayload;
  final String? userId;
  final String? kidLabel;

  CiervoSessionIdentityState copyWith({
    bool? loaded,
    String? code,
    String? username,
    String? qrPayload,
    String? userId,
    String? kidLabel,
    bool clearCode = false,
    bool clearUsername = false,
  }) => CiervoSessionIdentityState(
    loaded: loaded ?? this.loaded,
    code: clearCode ? null : code ?? this.code,
    username: clearUsername ? null : username ?? this.username,
    qrPayload: qrPayload ?? this.qrPayload,
    userId: userId ?? this.userId,
    kidLabel: kidLabel ?? this.kidLabel,
  );
}

class CiervoSessionIdentityBloc
    extends Bloc<CiervoSessionIdentityEvent, CiervoSessionIdentityState> {
  CiervoSessionIdentityBloc(
    this._session,
    this._kids,
    this._wallet,
    this._profile,
    this._selectedKid,
  ) : super(const CiervoSessionIdentityState()) {
    on<CiervoSessionIdentityLoad>(_onLoad, transformer: restartable());
    on<CiervoWalletIdentityLoad>(_onWallet, transformer: restartable());
  }

  final SessionManager _session;
  final KidMeRepository _kids;
  final WalletRepository _wallet;
  final ProfileRepository _profile;
  final SelectedKidContext _selectedKid;

  static CiervoSessionIdentityBloc create() => CiervoSessionIdentityBloc(
    getIt<SessionManager>(),
    getIt<KidMeRepository>(),
    getIt<WalletRepository>(),
    getIt<ProfileRepository>(),
    getIt<SelectedKidContext>(),
  );

  static Future<String?> resolveCode() async {
    final bloc = create()..add(const CiervoSessionIdentityLoad());
    final ready = await bloc.stream.firstWhere((state) => state.loaded);
    final code = ready.code;
    await bloc.close();
    return code;
  }

  static Future<String?> resolveUsername() async {
    final bloc = create()..add(const CiervoSessionIdentityLoad());
    final ready = await bloc.stream.firstWhere((state) => state.loaded);
    final username = ready.username;
    await bloc.close();
    return username;
  }

  static Future<CiervoWalletIdentity?> resolveWalletIdentity() async {
    final bloc = create()..add(const CiervoWalletIdentityLoad());
    final ready = await bloc.stream.firstWhere((state) => state.loaded);
    final code = ready.code;
    final payload = ready.qrPayload;
    final userId = ready.userId;
    await bloc.close();
    if (code == null || code.isEmpty) return null;
    return CiervoWalletIdentity(
      userId: userId ?? '',
      ciervoUserCode: code,
      qrPayload: payload,
    );
  }

  Future<void> _onWallet(
    CiervoWalletIdentityLoad event,
    Emitter<CiervoSessionIdentityState> emit,
  ) async {
    final result = await _wallet.myCiervoId();
    if (isClosed || emit.isDone) return;
    if (result case Success(value: final identity)) {
      emit(
        state.copyWith(
          loaded: true,
          code: identity.ciervoUserCode,
          qrPayload: identity.qrPayload,
          userId: identity.userId,
          clearCode: identity.ciervoUserCode.isEmpty,
        ),
      );
      return;
    }
    emit(state.copyWith(loaded: true, clearCode: true));
  }

  Future<void> _onLoad(
    CiervoSessionIdentityLoad event,
    Emitter<CiervoSessionIdentityState> emit,
  ) async {
    if (!_session.state.isAuthenticated) {
      emit(
        state.copyWith(loaded: true, clearCode: true, clearUsername: true),
      );
      return;
    }
    final token = await _session.accessToken();
    if (isClosed || emit.isDone) return;
    if (token == null || token.isEmpty) {
      emit(
        state.copyWith(loaded: true, clearCode: true, clearUsername: true),
      );
      return;
    }
    final claims = AuthTokenClaims.fromJwt(token);
    if (claims.routeKind == 'Kid') {
      final result = await _kids.profile();
      if (isClosed || emit.isDone) return;
      final profile = result.when(success: (value) => value, failure: (_) => null);
      final rawUser = profile?.username.trim() ?? '';
      emit(
        state.copyWith(
          loaded: true,
          code: profile != null && profile.ciervoUserCode.isNotEmpty
              ? profile.ciervoUserCode
              : null,
          clearCode: profile == null || profile.ciervoUserCode.isEmpty,
          username: rawUser.isEmpty
              ? null
              : (rawUser.startsWith('@') ? rawUser : '@$rawUser'),
          clearUsername: rawUser.isEmpty,
        ),
      );
      return;
    }

    String? code;
    String? qrPayload;
    if (_selectedKid.isActive) {
      code = _selectedKid.kidId;
    } else {
      final walletId = await _wallet.myCiervoId();
      if (isClosed || emit.isDone) return;
      if (walletId case Success(value: final identity)) {
        code = identity.ciervoUserCode;
        qrPayload = identity.qrPayload;
      }
      if (code == null || code.isEmpty) {
        final profile = await _profile.getMe();
        if (isClosed || emit.isDone) return;
        code = profile.when(success: (user) => user.ciervoUserCode, failure: (_) => null);
      }
    }

    final profile = await _profile.getMe();
    if (isClosed || emit.isDone) return;
    final username = profile.when(
      success: (user) {
        final raw = user.username?.trim();
        if (raw == null || raw.isEmpty) return null;
        return raw.startsWith('@') ? raw : '@$raw';
      },
      failure: (_) => null,
    );
    final kidLabel = _selectedKid.isActive
        ? (_selectedKid.kidName == null
              ? 'ID MENOR'
              : 'ID ${_selectedKid.kidName!.toUpperCase()}')
        : null;
    emit(
      state.copyWith(
        loaded: true,
        code: code,
        clearCode: code == null || code.isEmpty,
        username: username,
        clearUsername: username == null,
        qrPayload: qrPayload,
        kidLabel: kidLabel,
      ),
    );
  }
}
