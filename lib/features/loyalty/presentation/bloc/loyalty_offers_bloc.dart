import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/session/session_manager.dart';
import '../../data/loyalty_realtime.dart';
import '../../data/loyalty_repository.dart';
import '../../domain/loyalty_commerce.dart';

sealed class LoyaltyOffersEvent {
  const LoyaltyOffersEvent();
}

final class LoyaltyOffersStarted extends LoyaltyOffersEvent {
  const LoyaltyOffersStarted({required this.country, this.businessId});

  final String country;
  final int? businessId;
}

final class LoyaltyOffersCheckVersion extends LoyaltyOffersEvent {
  const LoyaltyOffersCheckVersion();
}

final class LoyaltyOffersForeground extends LoyaltyOffersEvent {
  const LoyaltyOffersForeground();
}

final class LoyaltyOffersQuote extends LoyaltyOffersEvent {
  const LoyaltyOffersQuote({
    required this.businessId,
    required this.paymentMethodCode,
    required this.amount,
    required this.name,
  });

  final int businessId;
  final String paymentMethodCode;
  final num amount;
  final String name;
}

class LoyaltyOffersState {
  const LoyaltyOffersState({
    this.loading = true,
    this.offers = const [],
    this.paymentMethods = const [],
    this.errorMessage,
    this.catalogVersion,
    this.platformCatalogVersion,
    this.quoteMessage,
    this.quoteNonce = 0,
  });

  final bool loading;
  final List<LoyaltyOffer> offers;
  final List<String> paymentMethods;
  final String? errorMessage;
  final int? catalogVersion;
  final int? platformCatalogVersion;
  final String? quoteMessage;
  final int quoteNonce;

  LoyaltyOffersState copyWith({
    bool? loading,
    List<LoyaltyOffer>? offers,
    List<String>? paymentMethods,
    String? errorMessage,
    int? catalogVersion,
    int? platformCatalogVersion,
    String? quoteMessage,
    int? quoteNonce,
    bool clearError = false,
  }) {
    return LoyaltyOffersState(
      loading: loading ?? this.loading,
      offers: offers ?? this.offers,
      paymentMethods: paymentMethods ?? this.paymentMethods,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      catalogVersion: catalogVersion ?? this.catalogVersion,
      platformCatalogVersion:
          platformCatalogVersion ?? this.platformCatalogVersion,
      quoteMessage: quoteMessage ?? this.quoteMessage,
      quoteNonce: quoteNonce ?? this.quoteNonce,
    );
  }
}

class LoyaltyOffersBloc extends Bloc<LoyaltyOffersEvent, LoyaltyOffersState> {
  LoyaltyOffersBloc(this._repository, {LoyaltyRealtime? realtime})
    : _realtime = realtime ?? LoyaltyRealtime(),
      super(const LoyaltyOffersState()) {
    on<LoyaltyOffersStarted>(_onStarted);
    on<LoyaltyOffersCheckVersion>(_onCheckVersion);
    on<LoyaltyOffersForeground>(_onForeground);
    on<LoyaltyOffersQuote>(_onQuote, transformer: droppable());
  }

  final LoyaltyRepository _repository;
  final LoyaltyRealtime _realtime;
  Timer? _poll;
  StreamSubscription<LoyaltyCampaignChanged>? _changes;
  String _country = 'CO';
  int? _businessId;

  Future<void> _onStarted(
    LoyaltyOffersStarted event,
    Emitter<LoyaltyOffersState> emit,
  ) async {
    _country = event.country;
    _businessId = event.businessId;
    await _load(emit, showLoading: true);
    await _rememberVersion(emit);
    _poll ??= Timer.periodic(const Duration(seconds: 60), (_) {
      if (!isClosed) add(const LoyaltyOffersCheckVersion());
    });
    await _listen();
  }

  Future<void> _onForeground(
    LoyaltyOffersForeground event,
    Emitter<LoyaltyOffersState> emit,
  ) => _onCheckVersion(const LoyaltyOffersCheckVersion(), emit);

  Future<void> _onCheckVersion(
    LoyaltyOffersCheckVersion event,
    Emitter<LoyaltyOffersState> emit,
  ) async {
    final result = await _repository.catalogVersion(businessId: _businessId);
    if (isClosed || emit.isDone) return;
    final changed = result.when(
      success: (version) {
        final differs =
            version.catalogVersion != state.catalogVersion ||
            version.platformCatalogVersion != state.platformCatalogVersion;
        if (differs) {
          emit(
            state.copyWith(
              catalogVersion: version.catalogVersion,
              platformCatalogVersion: version.platformCatalogVersion,
            ),
          );
        }
        return differs;
      },
      failure: (_) => false,
    );
    if (changed) await _load(emit, showLoading: false);
  }

  Future<void> _load(
    Emitter<LoyaltyOffersState> emit, {
    required bool showLoading,
  }) async {
    if (showLoading) emit(state.copyWith(loading: true, clearError: true));
    final offers = await _repository.offers(
      businessId: _businessId,
      country: _country,
    );
    if (isClosed || emit.isDone) return;
    List<String> methods = state.paymentMethods;
    final businessId = _businessId;
    if (businessId != null) {
      final loaded = await _repository.businessPaymentMethods(businessId);
      if (isClosed || emit.isDone) return;
      methods = loaded.when(
        success: (value) => value,
        failure: (_) => methods,
      );
    }
    offers.when(
      success: (value) => emit(
        state.copyWith(loading: false, offers: value, paymentMethods: methods),
      ),
      failure: (error) => emit(
        state.copyWith(
          loading: false,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onQuote(
    LoyaltyOffersQuote event,
    Emitter<LoyaltyOffersState> emit,
  ) async {
    final result = await _repository.quote(
      businessId: event.businessId,
      paymentMethodCode: event.paymentMethodCode,
      lines: [
        {'name': event.name, 'amount': event.amount},
      ],
    );
    if (isClosed || emit.isDone) return;
    final message = result.when(
      success: (quote) => quote.summary,
      failure: (error) => UserErrorMessage.from(error),
    );
    emit(
      state.copyWith(quoteMessage: message, quoteNonce: state.quoteNonce + 1),
    );
  }

  Future<void> _rememberVersion(Emitter<LoyaltyOffersState> emit) async {
    final result = await _repository.catalogVersion(businessId: _businessId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (version) => emit(
        state.copyWith(
          catalogVersion: version.catalogVersion,
          platformCatalogVersion: version.platformCatalogVersion,
        ),
      ),
      failure: (_) {},
    );
  }

  Future<void> _listen() async {
    await _changes?.cancel();
    final token = await getIt<SessionManager>().accessToken();
    if (token == null || isClosed) return;
    await _realtime.connect(token);
    _changes = _realtime.changes.listen((change) {
      if (isClosed) return;
      if (_businessId != null && change.businessId != _businessId) return;
      add(const LoyaltyOffersCheckVersion());
    });
  }

  @override
  Future<void> close() async {
    _poll?.cancel();
    await _changes?.cancel();
    await _realtime.dispose();
    return super.close();
  }
}
