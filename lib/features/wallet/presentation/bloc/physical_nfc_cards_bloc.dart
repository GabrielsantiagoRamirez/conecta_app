import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../kids/domain/entities/child_profile.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../domain/entities/nfc_models.dart';
import '../../domain/entities/wallet_card.dart';
import '../../domain/repositories/wallet_repository.dart';

sealed class PhysicalNfcCardsEvent {
  const PhysicalNfcCardsEvent();
}

final class PhysicalNfcCardsStarted extends PhysicalNfcCardsEvent {
  const PhysicalNfcCardsStarted(this.walletCard);

  final WalletCard? walletCard;
}

final class PhysicalNfcCardsReload extends PhysicalNfcCardsEvent {
  const PhysicalNfcCardsReload();
}

final class PhysicalNfcCardsRegister extends PhysicalNfcCardsEvent {
  const PhysicalNfcCardsRegister({
    required this.cardId,
    required this.cardUid,
    required this.label,
    this.countryCode,
    this.purpose = PhysicalNfcPurpose.pass,
    this.childProfileId,
    this.holderFirstName,
    this.holderLastName,
    this.holderDocumentType,
    this.holderDocumentNumber,
    this.holderAge,
    this.holderGender,
  });

  final String cardId;
  final String cardUid;
  final String label;
  final String? countryCode;
  final PhysicalNfcPurpose purpose;
  final int? childProfileId;
  final String? holderFirstName;
  final String? holderLastName;
  final String? holderDocumentType;
  final String? holderDocumentNumber;
  final int? holderAge;
  final String? holderGender;
}

final class PhysicalNfcCardsUpdate extends PhysicalNfcCardsEvent {
  const PhysicalNfcCardsUpdate({
    required this.id,
    required this.label,
    this.purpose,
    this.childProfileId,
  });

  final int id;
  final String label;
  final PhysicalNfcPurpose? purpose;
  final int? childProfileId;
}

final class PhysicalNfcCardsBlock extends PhysicalNfcCardsEvent {
  const PhysicalNfcCardsBlock(this.id);

  final int id;
}

final class PhysicalNfcCardsUnblock extends PhysicalNfcCardsEvent {
  const PhysicalNfcCardsUnblock(this.id);

  final int id;
}

final class PhysicalNfcCardsRevoke extends PhysicalNfcCardsEvent {
  const PhysicalNfcCardsRevoke(this.id);

  final int id;
}

enum PhysicalNfcCardsStatus { loading, loaded, failure }

class PhysicalNfcCardsState {
  const PhysicalNfcCardsState({
    this.status = PhysicalNfcCardsStatus.loading,
    this.cards = const [],
    this.children = const [],
    this.walletCard,
    this.errorMessage,
    this.successMessage,
    this.actionError,
    this.signal = 0,
  });

  final PhysicalNfcCardsStatus status;
  final List<PhysicalNfcCard> cards;
  final List<ChildProfile> children;
  final WalletCard? walletCard;
  final String? errorMessage;
  final String? successMessage;
  final Object? actionError;
  final int signal;

  bool get isLoading => status == PhysicalNfcCardsStatus.loading;

  PhysicalNfcCardsState copyWith({
    PhysicalNfcCardsStatus? status,
    List<PhysicalNfcCard>? cards,
    List<ChildProfile>? children,
    WalletCard? walletCard,
    String? errorMessage,
    String? successMessage,
    Object? actionError,
    int? signal,
    bool clearError = false,
    bool clearSuccess = false,
    bool clearActionError = false,
  }) {
    return PhysicalNfcCardsState(
      status: status ?? this.status,
      cards: cards ?? this.cards,
      children: children ?? this.children,
      walletCard: walletCard ?? this.walletCard,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      successMessage: clearSuccess
          ? null
          : successMessage ?? this.successMessage,
      actionError: clearActionError ? null : actionError ?? this.actionError,
      signal: signal ?? this.signal,
    );
  }
}

class PhysicalNfcCardsBloc
    extends Bloc<PhysicalNfcCardsEvent, PhysicalNfcCardsState> {
  PhysicalNfcCardsBloc(this._wallet, this._kids)
    : super(const PhysicalNfcCardsState()) {
    on<PhysicalNfcCardsStarted>(_onStarted);
    on<PhysicalNfcCardsReload>(_onReload);
    on<PhysicalNfcCardsRegister>(_onRegister, transformer: droppable());
    on<PhysicalNfcCardsUpdate>(_onUpdate, transformer: droppable());
    on<PhysicalNfcCardsBlock>(_onBlock, transformer: droppable());
    on<PhysicalNfcCardsUnblock>(_onUnblock, transformer: droppable());
    on<PhysicalNfcCardsRevoke>(_onRevoke, transformer: droppable());
  }

  final WalletRepository _wallet;
  final KidsRepository _kids;

  Future<void> _onStarted(
    PhysicalNfcCardsStarted event,
    Emitter<PhysicalNfcCardsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: PhysicalNfcCardsStatus.loading,
        walletCard: event.walletCard,
        clearError: true,
      ),
    );
    final childrenResult = await _kids.children();
    if (isClosed || emit.isDone) return;
    final children = childrenResult.when(
      success: (items) => items.where((child) => child.isActive).toList(),
      failure: (_) => state.children,
    );
    var walletCard = event.walletCard ?? state.walletCard;
    if (walletCard == null) {
      final cardsResult = await _wallet.cards();
      if (isClosed || emit.isDone) return;
      cardsResult.when(
        success: (cards) {
          final active = cards.where(
            (card) => !card.isInactive && !card.isBlocked,
          );
          walletCard =
              active.where((card) => card.isPrimary).firstOrNull ??
              active.firstOrNull;
        },
        failure: (_) {},
      );
    }
    emit(state.copyWith(children: children, walletCard: walletCard));
    await _loadCards(emit);
  }

  Future<void> _onReload(
    PhysicalNfcCardsReload event,
    Emitter<PhysicalNfcCardsState> emit,
  ) => _loadCards(emit);

  Future<void> _loadCards(Emitter<PhysicalNfcCardsState> emit) async {
    emit(
      state.copyWith(status: PhysicalNfcCardsStatus.loading, clearError: true),
    );
    final result = await _wallet.physicalNfcCards();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: PhysicalNfcCardsStatus.loaded,
          cards: items,
          clearError: true,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: PhysicalNfcCardsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _onRegister(
    PhysicalNfcCardsRegister event,
    Emitter<PhysicalNfcCardsState> emit,
  ) async {
    final result = await _wallet.registerPhysicalNfcCard(
      cardId: event.cardId,
      cardUid: event.cardUid,
      label: event.label,
      countryCode: event.countryCode,
      purpose: event.purpose,
      childProfileId: event.childProfileId,
      holderFirstName: event.holderFirstName,
      holderLastName: event.holderLastName,
      holderDocumentType: event.holderDocumentType,
      holderDocumentNumber: event.holderDocumentNumber,
      holderAge: event.holderAge,
      holderGender: event.holderGender,
    );
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (_) async {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            successMessage: 'Tarjeta física registrada.',
            clearActionError: true,
            signal: state.signal + 1,
          ),
        );
        await _loadCards(emit);
      },
      failure: (error) async {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            actionError: error,
            clearSuccess: true,
            signal: state.signal + 1,
          ),
        );
      },
    );
  }

  Future<void> _onUpdate(
    PhysicalNfcCardsUpdate event,
    Emitter<PhysicalNfcCardsState> emit,
  ) => _mutate(
    emit,
    () => _wallet.updatePhysicalNfcCard(
      id: event.id,
      label: event.label,
      purpose: event.purpose,
      childProfileId: event.childProfileId,
    ),
    'Etiqueta actualizada.',
  );

  Future<void> _onBlock(
    PhysicalNfcCardsBlock event,
    Emitter<PhysicalNfcCardsState> emit,
  ) => _mutate(
    emit,
    () => _wallet.blockPhysicalNfcCard(event.id),
    'Tarjeta bloqueada.',
  );

  Future<void> _onUnblock(
    PhysicalNfcCardsUnblock event,
    Emitter<PhysicalNfcCardsState> emit,
  ) => _mutate(
    emit,
    () => _wallet.unblockPhysicalNfcCard(event.id),
    'Tarjeta desbloqueada.',
  );

  Future<void> _onRevoke(
    PhysicalNfcCardsRevoke event,
    Emitter<PhysicalNfcCardsState> emit,
  ) => _mutate(
    emit,
    () => _wallet.revokePhysicalNfcCard(event.id),
    'Tarjeta revocada. El UID quedó libre.',
  );

  Future<void> _mutate<T>(
    Emitter<PhysicalNfcCardsState> emit,
    Future<Result<T>> Function() action,
    String successMessage,
  ) async {
    final result = await action();
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (_) async {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            successMessage: successMessage,
            clearActionError: true,
            signal: state.signal + 1,
          ),
        );
        await _loadCards(emit);
      },
      failure: (error) async {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            actionError: error,
            clearSuccess: true,
            signal: state.signal + 1,
          ),
        );
      },
    );
  }
}
