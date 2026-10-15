import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/session/auth_token_claims.dart';
import '../../../../core/session/session_manager.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';

sealed class HomeServicesEvent {
  const HomeServicesEvent();
}

final class HomeServicesResolveRole extends HomeServicesEvent {
  const HomeServicesResolveRole();
}

final class HomeServicesLoadPrimaryCard extends HomeServicesEvent {
  const HomeServicesLoadPrimaryCard();
}

class HomeServicesState {
  const HomeServicesState({
    this.roleSeq = 0,
    this.isKid = false,
    this.cardSeq = 0,
    this.primaryCard,
    this.cardResolved = false,
  });

  final int roleSeq;
  final bool isKid;
  final int cardSeq;
  final WalletCard? primaryCard;
  final bool cardResolved;

  HomeServicesState copyWith({
    int? roleSeq,
    bool? isKid,
    int? cardSeq,
    WalletCard? primaryCard,
    bool? cardResolved,
    bool clearCard = false,
  }) => HomeServicesState(
    roleSeq: roleSeq ?? this.roleSeq,
    isKid: isKid ?? this.isKid,
    cardSeq: cardSeq ?? this.cardSeq,
    primaryCard: clearCard ? null : primaryCard ?? this.primaryCard,
    cardResolved: cardResolved ?? this.cardResolved,
  );
}

class HomeServicesBloc extends Bloc<HomeServicesEvent, HomeServicesState> {
  HomeServicesBloc(this._session, this._wallet) : super(const HomeServicesState()) {
    on<HomeServicesResolveRole>(_onRole, transformer: restartable());
    on<HomeServicesLoadPrimaryCard>(_onCard, transformer: restartable());
  }

  final SessionManager _session;
  final WalletRepository _wallet;

  static HomeServicesBloc create() => HomeServicesBloc(
    getIt<SessionManager>(),
    getIt<WalletRepository>(),
  );

  Future<void> _onRole(
    HomeServicesResolveRole event,
    Emitter<HomeServicesState> emit,
  ) async {
    final tokens = await _session.tokens();
    if (isClosed || emit.isDone) return;
    final token = tokens?.accessToken;
    final isKid =
        token != null &&
        token.isNotEmpty &&
        AuthTokenClaims.fromJwt(token).routeKind == 'Kid';
    emit(state.copyWith(isKid: isKid, roleSeq: state.roleSeq + 1));
  }

  Future<void> _onCard(
    HomeServicesLoadPrimaryCard event,
    Emitter<HomeServicesState> emit,
  ) async {
    final result = await _wallet.cards();
    if (isClosed || emit.isDone) return;
    final card = result.when(
      success: (cards) {
        if (cards.isEmpty) return null;
        for (final item in cards) {
          if (item.isPrimary) return item;
        }
        return cards.first;
      },
      failure: (_) => null,
    );
    emit(
      state.copyWith(
        primaryCard: card,
        clearCard: card == null,
        cardResolved: true,
        cardSeq: state.cardSeq + 1,
      ),
    );
  }
}
