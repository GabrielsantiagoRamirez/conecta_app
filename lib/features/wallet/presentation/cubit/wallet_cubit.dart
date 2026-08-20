import 'dart:async';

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
import 'wallet_state.dart';

class WalletCubit extends Cubit<WalletState> {
  WalletCubit(
    this._repository, {
    PlatformOperationsRepository? platformOperations,
  }) : _platformOperations = platformOperations,
       super(const WalletState());

  final WalletRepository _repository;
  final PlatformOperationsRepository? _platformOperations;

  PlatformOperationsRepository? get _platform {
    if (_platformOperations != null) return _platformOperations;
    if (getIt.isRegistered<PlatformOperationsRepository>()) {
      return getIt<PlatformOperationsRepository>();
    }
    return null;
  }

  Future<void> load() async {
    emit(state.copyWith(status: WalletStatus.loading, clearMessages: true));
    final cardsFuture = _repository.cards();
    final ciervoIdFuture = _repository.myCiervoId();
    final result = await cardsFuture;
    String? ciervoUserCode;
    final idResult = await ciervoIdFuture;
    idResult.when(
      success: (identity) => ciervoUserCode = identity.ciervoUserCode,
      failure: (_) {},
    );
    await result.when(
      success: (cards) async {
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
        await loadPaymentRequests();
        if (selected != null) await selectCard(selected);
      },
      failure: (error) async => emit(
        state.copyWith(
          status: WalletStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          ciervoUserCode: ciervoUserCode,
        ),
      ),
    );
  }

  Future<void> selectCard(WalletCard card) async {
    emit(state.copyWith(selectedCard: card, status: WalletStatus.loading));
    final result = await _repository.transactions(card.id);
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

  Future<void> setPrimary(String cardId) => _cardAction(
    () => _repository.setPrimary(cardId),
    'Tarjeta principal actualizada.',
  );

  Future<void> block(String cardId) => _cardAction(
    () => _repository.block(cardId),
    'Tarjeta bloqueada.',
    blockCard: true,
  );

  Future<void> unblock(String cardId) => _cardAction(
    () => _repository.unblock(cardId),
    'Tarjeta desbloqueada.',
    unblockCard: true,
  );

  Future<void> delete(String cardId) =>
      _cardAction(() => _repository.delete(cardId), 'Tarjeta eliminada.');

  Future<void> pollRechargeIntent(String intentId) async {
    emit(
      state.copyWith(status: WalletStatus.actionLoading, clearMessages: true),
    );
    RechargeIntent? last;
    for (var attempt = 0; attempt < 20; attempt++) {
      final result = await _repository.rechargeIntent(intentId);
      result.when(success: (intent) => last = intent, failure: (_) {});
      if (last?.isTerminal == true) break;
      if (attempt < 19) {
        await Future<void>.delayed(const Duration(seconds: 3));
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
      await load();
    }
  }

  Future<void> syncRechargeIntent(String intentId) async {
    emit(
      state.copyWith(status: WalletStatus.actionLoading, clearMessages: true),
    );
    final result = await _repository.syncRechargeIntent(intentId);
    await result.when(
      success: (intent) async {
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
          await load();
        }
      },
      failure: (error) async => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> createRechargeIntent(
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

  Future<void> resolveUser(String code) async {
    emit(
      state.copyWith(
        status: WalletStatus.actionLoading,
        clearMessages: true,
        clearResolvedUser: true,
      ),
    );
    final result = await _repository.resolveUser(code);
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

  Future<void> transfer({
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
        load();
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

  Future<void> requestMoney({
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
    result.when(
      success: (_) {
        emit(
          state.copyWith(
            status: WalletStatus.loaded,
            successMessage: 'Solicitud enviada.',
          ),
        );
        _refreshNotificationsInbox();
        loadPaymentRequests();
      },
      failure: (error) => emit(
        state.copyWith(
          status: WalletStatus.loaded,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> loadPaymentRequests() async {
    final inbox = await _repository.paymentRequestsInbox();
    final sent = await _repository.paymentRequestsSent();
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

  Future<void> approvePaymentRequest(
    String id, {
    bool useBackupCard = false,
    String? familyPaymentCardId,
  }) => _paymentRequestAction(
    () => _repository.approvePaymentRequest(
      id,
      useBackupCard: useBackupCard,
      familyPaymentCardId: familyPaymentCardId,
    ),
    'Solicitud aprobada.',
  );

  Future<void> rejectPaymentRequest(String id, String reason) =>
      _paymentRequestAction(
        () => _repository.rejectPaymentRequest(id, reason),
        'Solicitud rechazada.',
      );

  Future<void> cancelPaymentRequest(String id) => _paymentRequestAction(
    () => _repository.cancelPaymentRequest(id),
    'Solicitud cancelada.',
  );

  Future<void> rechargeByCiervoId({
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
    await result.when(
      success: (_) async {
        final cardsResult = await _repository.cards();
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
                status: cards.isEmpty
                    ? WalletStatus.empty
                    : WalletStatus.loaded,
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
          await _refreshTransactions(selected);
        }
      },
      failure: (error) async {
        if (selectedId != null && (blockCard || unblockCard)) {
          await load();
        }
        emit(
          state.copyWith(
            status: WalletStatus.loaded,
            errorMessage: UserErrorMessage.from(error),
          ),
        );
      },
    );
  }

  Future<void> _refreshTransactions(WalletCard card) async {
    final result = await _repository.transactions(card.id);
    result.when(
      success: (transactions) =>
          emit(state.copyWith(transactions: transactions)),
      failure: (_) {},
    );
  }

  Future<void> _paymentRequestAction(
    Future<Result<dynamic>> Function() action,
    String successMessage,
  ) async {
    emit(
      state.copyWith(status: WalletStatus.actionLoading, clearMessages: true),
    );
    final result = await action();
    result.when(
      success: (_) {
        emit(
          state.copyWith(
            status: WalletStatus.loaded,
            successMessage: successMessage,
          ),
        );
        _refreshNotificationsInbox();
        loadPaymentRequests();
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
          return 'Esta operación está bloqueada. El riesgo lo decide Ciervo, no la app.';
        }
        return null;
      },
      failure: (error) {
        if (error is AppException && error.statusCode == 404) return null;
        return UserErrorMessage.from(error);
      },
    );
  }

  Future<void> _pollOperation({
    required String type,
    required String id,
  }) async {
    final platform = _platform;
    if (platform == null || id.trim().isEmpty) return;
    await platform.status(type: type, id: id);
  }
}
