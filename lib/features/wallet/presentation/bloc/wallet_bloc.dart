import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/notifications/notifications_sync.dart';
import '../../../../core/platform/platform_models.dart';
import '../../../../core/platform/platform_operations_repository.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/recharge_intent.dart';
import '../../domain/entities/wallet_card.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../cubit/wallet_state.dart';
import 'wallet_event.dart';

class WalletBloc extends Bloc<WalletEvent, WalletState> {
  WalletBloc(
    this._repository, {
    PlatformOperationsRepository? platformOperations,
  }) : _platformOperations = platformOperations,
       super(const WalletState()) {
    on<WalletLoad>(_onLoad);
    on<WalletSelectCard>(_onSelectCard);
    on<WalletSetPrimary>(_onSetPrimary);
    on<WalletBlock>(_onBlock);
    on<WalletUnblock>(_onUnblock);
    on<WalletDelete>(_onDelete);
    on<WalletPollRechargeIntent>(_onPollRechargeIntent, transformer: droppable());
    on<WalletSyncRechargeIntent>(_onSyncRechargeIntent, transformer: droppable());
    on<WalletCreateRechargeIntent>(
      _onCreateRechargeIntent,
      transformer: droppable(),
    );
    on<WalletResolveUser>(_onResolveUser);
    on<WalletTransfer>(_onTransfer, transformer: droppable());
    on<WalletRequestMoney>(_onRequestMoney, transformer: droppable());
    on<WalletLoadPaymentRequests>(_onLoadPaymentRequests);
    on<WalletApprovePaymentRequest>(
      _onApprovePaymentRequest,
      transformer: droppable(),
    );
    on<WalletRejectPaymentRequest>(
      _onRejectPaymentRequest,
      transformer: droppable(),
    );
    on<WalletCancelPaymentRequest>(
      _onCancelPaymentRequest,
      transformer: droppable(),
    );
    on<WalletRechargeByCiervoId>(
      _onRechargeByCiervoId,
      transformer: droppable(),
    );
  }

  final WalletRepository _repository;
  final PlatformOperationsRepository? _platformOperations;

  PlatformOperationsRepository? get _platform {
    if (_platformOperations != null) return _platformOperations;
    if (getIt.isRegistered<PlatformOperationsRepository>()) {
      return getIt<PlatformOperationsRepository>();
    }
    return null;
  }

  bool _open(Emitter<WalletState> emit) => !isClosed && !emit.isDone;

  Future<void> _onLoad(WalletLoad event, Emitter<WalletState> emit) =>
      _load(emit);

  Future<void> _onSelectCard(
    WalletSelectCard event,
    Emitter<WalletState> emit,
  ) => _selectCard(emit, event.card);

  Future<void> _onSetPrimary(
    WalletSetPrimary event,
    Emitter<WalletState> emit,
  ) => _cardAction(
    emit,
    () => _repository.setPrimary(event.cardId),
    'Tarjeta principal actualizada.',
  );

  Future<void> _onBlock(WalletBlock event, Emitter<WalletState> emit) =>
      _cardAction(
        emit,
        () => _repository.block(event.cardId),
        'Tarjeta bloqueada.',
        blockCard: true,
      );

  Future<void> _onUnblock(WalletUnblock event, Emitter<WalletState> emit) =>
      _cardAction(
        emit,
        () => _repository.unblock(event.cardId),
        'Tarjeta desbloqueada.',
        unblockCard: true,
      );

  Future<void> _onDelete(WalletDelete event, Emitter<WalletState> emit) =>
      _cardAction(
        emit,
        () => _repository.delete(event.cardId),
        'Tarjeta eliminada.',
      );

  Future<void> _onPollRechargeIntent(
    WalletPollRechargeIntent event,
    Emitter<WalletState> emit,
  ) => _pollRechargeIntent(emit, event.intentId);

  Future<void> _onSyncRechargeIntent(
    WalletSyncRechargeIntent event,
    Emitter<WalletState> emit,
  ) => _syncRechargeIntent(emit, event.intentId);

  Future<void> _onCreateRechargeIntent(
    WalletCreateRechargeIntent event,
    Emitter<WalletState> emit,
  ) => _createRechargeIntent(
    emit,
    event.cardId,
    event.amount,
    currency: event.currency,
  );

  Future<void> _onResolveUser(
    WalletResolveUser event,
    Emitter<WalletState> emit,
  ) => _resolveUser(emit, event.code);

  Future<void> _onTransfer(WalletTransfer event, Emitter<WalletState> emit) =>
      _transfer(
        emit,
        targetCiervoUserCode: event.targetCiervoUserCode,
        amount: event.amount,
        description: event.description,
        walletCardId: event.walletCardId,
        currency: event.currency,
      );

  Future<void> _onRequestMoney(
    WalletRequestMoney event,
    Emitter<WalletState> emit,
  ) => _requestMoney(
    emit,
    payerUserId: event.payerUserId,
    payerCiervoUserCode: event.payerCiervoUserCode,
    amount: event.amount,
    description: event.description,
    chatConversationId: event.chatConversationId,
    businessId: event.businessId,
    bookingId: event.bookingId,
    currency: event.currency,
    preferredPaymentMethod: event.preferredPaymentMethod,
  );

  Future<void> _onLoadPaymentRequests(
    WalletLoadPaymentRequests event,
    Emitter<WalletState> emit,
  ) => _loadPaymentRequests(emit);

  Future<void> _onApprovePaymentRequest(
    WalletApprovePaymentRequest event,
    Emitter<WalletState> emit,
  ) => _paymentRequestAction(
    emit,
    () => _repository.approvePaymentRequest(
      event.id,
      useBackupCard: event.useBackupCard,
      familyPaymentCardId: event.familyPaymentCardId,
    ),
    'Solicitud aprobada.',
  );

  Future<void> _onRejectPaymentRequest(
    WalletRejectPaymentRequest event,
    Emitter<WalletState> emit,
  ) => _paymentRequestAction(
    emit,
    () => _repository.rejectPaymentRequest(event.id, event.reason),
    'Solicitud rechazada.',
  );

  Future<void> _onCancelPaymentRequest(
    WalletCancelPaymentRequest event,
    Emitter<WalletState> emit,
  ) => _paymentRequestAction(
    emit,
    () => _repository.cancelPaymentRequest(event.id),
    'Solicitud cancelada.',
  );

  Future<void> _onRechargeByCiervoId(
    WalletRechargeByCiervoId event,
    Emitter<WalletState> emit,
  ) => _rechargeByCiervoId(
    emit,
    targetCiervoUserCode: event.targetCiervoUserCode,
    amount: event.amount,
    description: event.description,
    currency: event.currency,
  );

  Future<void> _load(Emitter<WalletState> emit) async {
    emit(state.copyWith(status: WalletStatus.loading, clearMessages: true));
    final cardsFuture = _repository.cards();
    final ciervoIdFuture = _repository.myCiervoId();
    final result = await cardsFuture;
    if (!_open(emit)) return;
    String? ciervoUserCode;
    final idResult = await ciervoIdFuture;
    if (!_open(emit)) return;
    idResult.when(
      success: (identity) => ciervoUserCode = identity.ciervoUserCode,
      failure: (_) {},
    );
    await result.when(
      success: (cards) async {
        if (!_open(emit)) return;
        final selected = cards.isEmpty
            ? null
            : cards.firstWhere(
                (card) => card.isPrimary,
                orElse: () => cards.first,
              );
        emit(
          state.copyWith(
            status: cards.isEmpty ? WalletStatus.empty : WalletStatus.loaded,
            cards: cards,
            selectedCard: selected,
            ciervoUserCode: ciervoUserCode,
          ),
        );
        await _loadPaymentRequests(emit);
        if (!_open(emit)) return;
        if (selected != null) await _selectCard(emit, selected);
      },
      failure: (error) async {
        if (!_open(emit)) return;
        emit(
          state.copyWith(
            status: WalletStatus.failure,
            errorMessage: UserErrorMessage.from(error),
            ciervoUserCode: ciervoUserCode,
          ),
        );
      },
    );
  }

  Future<void> _selectCard(Emitter<WalletState> emit, WalletCard card) async {
    emit(state.copyWith(selectedCard: card, status: WalletStatus.loading));
    final result = await _repository.transactions(card.id);
    if (!_open(emit)) return;
    result.when(
      success: (transactions) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          selectedCard: card,
          transactions: transactions,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: WalletStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _pollRechargeIntent(
    Emitter<WalletState> emit,
    String intentId,
  ) async {
    RechargeIntent? last;
    for (var attempt = 0; attempt < 20; attempt++) {
      final result = await _repository.rechargeIntent(intentId);
      if (!_open(emit)) return;
      result.when(success: (intent) => last = intent, failure: (_) {});
      if (last?.isTerminal == true) break;
      if (attempt < 19) {
        await Future<void>.delayed(const Duration(seconds: 3));
        if (!_open(emit)) return;
      }
    }
    if (last == null) {
      emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: 'No se pudo confirmar el pago. Intenta de nuevo.',
        ),
      );
      return;
    }
    final mapped = last!;
    emit(
      state.copyWith(
        status: WalletStatus.loaded,
        rechargeIntent: mapped,
        successMessage: mapped.isSucceeded
            ? 'Recarga acreditada correctamente.'
            : mapped.isRejected
            ? 'Pago rechazado. Intenta nuevamente.'
            : 'Estado de recarga: ${mapped.statusLabel}',
      ),
    );
    if (mapped.isSucceeded) {
      _refreshNotificationsInbox();
      await _load(emit);
    }
  }

  Future<void> _syncRechargeIntent(
    Emitter<WalletState> emit,
    String intentId,
  ) async {
    emit(
      state.copyWith(status: WalletStatus.actionLoading, clearMessages: true),
    );
    final result = await _repository.syncRechargeIntent(intentId);
    if (!_open(emit)) return;
    await result.when(
      success: (intent) async {
        if (!_open(emit)) return;
        emit(
          state.copyWith(
            status: WalletStatus.loaded,
            rechargeIntent: intent,
            successMessage: intent.isSucceeded
                ? 'Recarga acreditada correctamente.'
                : 'Estado de recarga: ${intent.statusLabel}',
          ),
        );
        if (intent.isSucceeded) {
          _refreshNotificationsInbox();
          await _load(emit);
        }
      },
      failure: (error) async {
        if (!_open(emit)) return;
        emit(
          state.copyWith(
            status: WalletStatus.loaded,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _createRechargeIntent(
    Emitter<WalletState> emit,
    String cardId,
    double amount, {
    String? currency,
  }) async {
    emit(
      state.copyWith(
        status: WalletStatus.actionLoading,
        clearMessages: true,
        clearRechargeIntent: true,
      ),
    );
    final result = await _repository.createRechargeIntent(
      cardId: cardId,
      amount: amount,
      currency: currency,
    );
    if (!_open(emit)) return;
    result.when(
      success: (intent) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          rechargeIntent: intent,
          successMessage: 'Recarga creada. Completa el pago en Mercado Pago.',
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _resolveUser(Emitter<WalletState> emit, String code) async {
    final lookup = _normalizeLookup(code);
    if (lookup.isEmpty) {
      emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: 'Escribe el Trans Conecta ID o @usuario del destinatario.',
          clearResolvedUser: true,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        status: WalletStatus.actionLoading,
        clearMessages: true,
        clearResolvedUser: true,
      ),
    );
    final result = await _repository.resolveUser(lookup);
    if (!_open(emit)) return;
    result.when(
      success: (user) =>
          emit(state.copyWith(status: WalletStatus.loaded, resolvedUser: user)),
      failure: (error) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _transfer(
    Emitter<WalletState> emit, {
    required String targetCiervoUserCode,
    required double amount,
    required String description,
    String? walletCardId,
    String currency = 'COP',
  }) async {
    emit(
      state.copyWith(
        status: WalletStatus.actionLoading,
        clearMessages: true,
        clearTransferResult: true,
      ),
    );
    final receiverUserId = int.tryParse(state.resolvedUser?.userId ?? '');
    final preview = await _previewCharge(
      type: 'TRANSFER',
      amount: amount,
      currency: currency,
      receiverUserId: receiverUserId,
    );
    if (!_open(emit)) return;
    if (preview != null) {
      emit(state.copyWith(status: WalletStatus.loaded, errorMessage: preview));
      return;
    }
    final result = await _repository.transfer(
      targetCiervoUserCode: targetCiervoUserCode,
      amount: amount,
      description: description,
      walletCardId: walletCardId,
      currency: currency,
    );
    if (!_open(emit)) return;
    result.when(
      success: (transfer) {
        emit(
          state.copyWith(
            status: WalletStatus.loaded,
            transferResult: transfer,
            successMessage: 'Transferencia realizada.',
          ),
        );
        _refreshNotificationsInbox();
        add(const WalletLoad());
        unawaited(_pollOperation(type: 'TRANSFER', id: transfer.id));
      },
      failure: (error) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _requestMoney(
    Emitter<WalletState> emit, {
    String? payerUserId,
    String? payerCiervoUserCode,
    required double amount,
    required String description,
    String? chatConversationId,
    int? businessId,
    int? bookingId,
    String currency = 'COP',
    String? preferredPaymentMethod,
  }) async {
    emit(
      state.copyWith(status: WalletStatus.actionLoading, clearMessages: true),
    );
    final result = await _repository.requestMoney(
      payerUserId: payerUserId,
      payerCiervoUserCode: payerCiervoUserCode,
      amount: amount,
      description: description,
      chatConversationId: chatConversationId,
      businessId: businessId,
      bookingId: bookingId,
      currency: currency,
      preferredPaymentMethod: preferredPaymentMethod,
    );
    if (!_open(emit)) return;
    result.when(
      success: (_) {
        emit(
          state.copyWith(
            status: WalletStatus.loaded,
            successMessage: 'Solicitud enviada.',
          ),
        );
        _refreshNotificationsInbox();
        add(const WalletLoadPaymentRequests());
      },
      failure: (error) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _loadPaymentRequests(Emitter<WalletState> emit) async {
    final inbox = await _repository.paymentRequestsInbox();
    if (!_open(emit)) return;
    final sent = await _repository.paymentRequestsSent();
    if (!_open(emit)) return;
    inbox.when(
      success: (items) => emit(state.copyWith(inboxRequests: items)),
      failure: (error) =>
          emit(state.copyWith(errorMessage: UserErrorMessage.from(error))),
    );
    sent.when(
      success: (items) => emit(state.copyWith(sentRequests: items)),
      failure: (error) =>
          emit(state.copyWith(errorMessage: UserErrorMessage.from(error))),
    );
  }

  Future<void> _rechargeByCiervoId(
    Emitter<WalletState> emit, {
    required String targetCiervoUserCode,
    required double amount,
    String? description,
    String currency = 'COP',
  }) async {
    emit(
      state.copyWith(
        status: WalletStatus.actionLoading,
        clearMessages: true,
        clearRechargeIntent: true,
      ),
    );
    final result = await _repository.rechargeByCiervoId(
      targetCiervoUserCode: targetCiervoUserCode,
      amount: amount,
      description: description,
      currency: currency,
    );
    if (!_open(emit)) return;
    result.when(
      success: (intent) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          rechargeIntent: intent,
          successMessage: 'Recarga creada. Completa el pago en Mercado Pago.',
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _cardAction(
    Emitter<WalletState> emit,
    Future<Result<void>> Function() action,
    String successMessage, {
    bool blockCard = false,
    bool unblockCard = false,
  }) async {
    final selectedId = state.selectedCard?.id;
    emit(
      state.copyWith(status: WalletStatus.actionLoading, clearMessages: true),
    );

    if (selectedId != null && (blockCard || unblockCard)) {
      final updatedCards = state.cards
          .map(
            (card) => card.id == selectedId
                ? WalletCard(
                    id: card.id,
                    name: card.name,
                    balance: card.balance,
                    heldBalance: card.heldBalance,
                    availableBalance: card.availableBalance,
                    currency: card.currency,
                    status: blockCard
                        ? 'blocked'
                        : unblockCard
                        ? 'active'
                        : card.status,
                    isPrimary: card.isPrimary,
                    mask: card.mask,
                    isBlocked: blockCard
                        ? true
                        : unblockCard
                        ? false
                        : card.isBlocked,
                  )
                : card,
          )
          .toList();
      final updatedSelected = updatedCards
          .where((card) => card.id == selectedId)
          .firstOrNull;
      emit(
        state.copyWith(
          status: WalletStatus.loaded,
          cards: updatedCards,
          selectedCard: updatedSelected,
        ),
      );
    }

    final result = await action();
    if (!_open(emit)) return;
    await result.when(
      success: (_) async {
        if (!_open(emit)) return;
        final cardsResult = await _repository.cards();
        if (!_open(emit)) return;
        cardsResult.when(
          success: (cards) {
            WalletCard? selected;
            if (selectedId != null) {
              selected = cards.where((c) => c.id == selectedId).firstOrNull;
            }
            selected ??=
                cards.where((c) => c.isPrimary).firstOrNull ??
                cards.firstOrNull;
            emit(
              state.copyWith(
                status: cards.isEmpty ? WalletStatus.empty : WalletStatus.loaded,
                cards: cards,
                selectedCard: selected,
                successMessage: successMessage,
              ),
            );
          },
          failure: (error) => emit(
            state.copyWith(
              status: WalletStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          ),
        );
        _refreshNotificationsInbox();
        final selected = state.selectedCard;
        if (selected != null) {
          await _refreshTransactions(emit, selected);
        }
      },
      failure: (error) async {
        if (!_open(emit)) return;
        if (selectedId != null && (blockCard || unblockCard)) {
          await _load(emit);
        }
        if (!_open(emit)) return;
        emit(
          state.copyWith(
            status: WalletStatus.loaded,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _refreshTransactions(
    Emitter<WalletState> emit,
    WalletCard card,
  ) async {
    final result = await _repository.transactions(card.id);
    if (!_open(emit)) return;
    result.when(
      success: (transactions) => emit(state.copyWith(transactions: transactions)),
      failure: (_) {},
    );
  }

  Future<void> _paymentRequestAction(
    Emitter<WalletState> emit,
    Future<Result<dynamic>> Function() action,
    String successMessage,
  ) async {
    emit(
      state.copyWith(status: WalletStatus.actionLoading, clearMessages: true),
    );
    final result = await action();
    if (!_open(emit)) return;
    result.when(
      success: (_) {
        emit(
          state.copyWith(
            status: WalletStatus.loaded,
            successMessage: successMessage,
          ),
        );
        _refreshNotificationsInbox();
        add(const WalletLoadPaymentRequests());
      },
      failure: (error) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _refreshNotificationsInbox() {
    if (getIt.isRegistered<NotificationsSync>()) {
      getIt<NotificationsSync>().notifyInboxMayHaveChanged();
    }
  }

  Future<String?> _previewCharge({
    required String type,
    required double amount,
    required String currency,
    int? businessId,
    int? receiverUserId,
  }) async {
    final platform = _platform;
    if (platform == null) return null;
    final result = await platform.preview(
      PlatformOperationPreviewRequest(
        type: type,
        amount: amount,
        currency: currency,
        businessId: businessId,
        receiverUserId: receiverUserId,
      ),
    );
    return result.when(
      success: (preview) {
        if (preview.blocked) {
          return 'Esta operación está bloqueada. El riesgo lo decide Trans Conecta, no la app.';
        }
        return null;
      },
      failure: (error) {
        if (error is AppException && error.statusCode == 404) return null;
        return UserErrorMessage.from(error);
      },
    );
  }

  Future<void> _pollOperation({required String type, required String id}) async {
    final platform = _platform;
    if (platform == null || id.trim().isEmpty) return;
    await platform.status(type: type, id: id);
  }

  String _normalizeLookup(String raw) {
    var value = raw.trim();
    if (value.startsWith('@')) {
      value = value.substring(1).trim();
    }
    return value.replaceAll(RegExp(r'\s+'), '');
  }
}
