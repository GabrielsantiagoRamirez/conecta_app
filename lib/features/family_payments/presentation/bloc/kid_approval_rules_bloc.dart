import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../domain/entities/kid_parental_rules.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class KidApprovalRulesEvent {
  const KidApprovalRulesEvent();
}

final class KidApprovalRulesStarted extends KidApprovalRulesEvent {
  const KidApprovalRulesStarted();
}

final class KidApprovalRulesSaveRequested extends KidApprovalRulesEvent {
  const KidApprovalRulesSaveRequested({
    required this.requireApprovalFromAmount,
    required this.alwaysApprovedCategoryIds,
    required this.alwaysManualCategoryIds,
  });

  final double? requireApprovalFromAmount;
  final List<int> alwaysApprovedCategoryIds;
  final List<int> alwaysManualCategoryIds;
}

enum KidApprovalRulesStatus { initial, loading, ready, failure }

class KidApprovalRulesState {
  const KidApprovalRulesState({
    this.status = KidApprovalRulesStatus.initial,
    this.saving = false,
    this.requireApprovalFromAmount,
    this.alwaysApprovedCategoryIds = const [],
    this.alwaysManualCategoryIds = const [],
    this.categories = const [],
    this.formNonce = 0,
    this.errorMessage,
    this.notice,
    this.noticeNonce = 0,
  });

  final KidApprovalRulesStatus status;
  final bool saving;
  final double? requireApprovalFromAmount;
  final List<int> alwaysApprovedCategoryIds;
  final List<int> alwaysManualCategoryIds;
  final List<Map<String, dynamic>> categories;
  final int formNonce;
  final String? errorMessage;
  final String? notice;
  final int noticeNonce;

  KidApprovalRulesState copyWith({
    KidApprovalRulesStatus? status,
    bool? saving,
    double? requireApprovalFromAmount,
    List<int>? alwaysApprovedCategoryIds,
    List<int>? alwaysManualCategoryIds,
    List<Map<String, dynamic>>? categories,
    int? formNonce,
    String? errorMessage,
    String? notice,
    int? noticeNonce,
    bool clearAmount = false,
    bool clearError = false,
    bool clearNotice = false,
  }) {
    return KidApprovalRulesState(
      status: status ?? this.status,
      saving: saving ?? this.saving,
      requireApprovalFromAmount: clearAmount
          ? null
          : requireApprovalFromAmount ?? this.requireApprovalFromAmount,
      alwaysApprovedCategoryIds:
          alwaysApprovedCategoryIds ?? this.alwaysApprovedCategoryIds,
      alwaysManualCategoryIds:
          alwaysManualCategoryIds ?? this.alwaysManualCategoryIds,
      categories: categories ?? this.categories,
      formNonce: formNonce ?? this.formNonce,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeNonce: noticeNonce ?? this.noticeNonce,
    );
  }
}

class KidApprovalRulesBloc
    extends Bloc<KidApprovalRulesEvent, KidApprovalRulesState> {
  KidApprovalRulesBloc(this._family, this._kids, this.kidId)
    : super(const KidApprovalRulesState()) {
    on<KidApprovalRulesStarted>(_onStarted);
    on<KidApprovalRulesSaveRequested>(_onSave, transformer: droppable());
  }

  final FamilyPaymentsRepository _family;
  final KidsRepository _kids;
  final String kidId;

  Future<void> _onStarted(
    KidApprovalRulesStarted event,
    Emitter<KidApprovalRulesState> emit,
  ) async {
    emit(
      state.copyWith(
        status: KidApprovalRulesStatus.loading,
        clearError: true,
        clearNotice: true,
      ),
    );
    final rules = await _family.kidApprovalRules(kidId);
    if (isClosed || emit.isDone) return;
    final categories = await _kids.categoryCandidates(kidId);
    if (isClosed || emit.isDone) return;

    String? message;
    var amount = state.requireApprovalFromAmount;
    var approved = state.alwaysApprovedCategoryIds;
    var manual = state.alwaysManualCategoryIds;
    var items = state.categories;
    switch (rules) {
      case Success(:final value):
        amount = value.requireApprovalFromAmount;
        approved = List<int>.from(value.alwaysApprovedCategoryIds);
        manual = List<int>.from(value.alwaysManualCategoryIds);
      case Failure(:final error):
        message = UserErrorMessage.from(error);
    }
    switch (categories) {
      case Success(:final value):
        items = _mapList(value);
      case Failure(:final error):
        message ??= UserErrorMessage.from(error);
    }
    if (message != null) {
      emit(
        state.copyWith(
          status: KidApprovalRulesStatus.failure,
          saving: false,
          errorMessage: message,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        status: KidApprovalRulesStatus.ready,
        saving: false,
        requireApprovalFromAmount: amount,
        clearAmount: amount == null,
        alwaysApprovedCategoryIds: approved,
        alwaysManualCategoryIds: manual,
        categories: items,
        formNonce: state.formNonce + 1,
        clearError: true,
      ),
    );
  }

  Future<void> _onSave(
    KidApprovalRulesSaveRequested event,
    Emitter<KidApprovalRulesState> emit,
  ) async {
    emit(state.copyWith(saving: true, clearNotice: true));
    final result = await _family.saveKidApprovalRules(
      kidId: kidId,
      rules: KidApprovalRules(
        requireApprovalFromAmount: event.requireApprovalFromAmount,
        alwaysApprovedCategoryIds: event.alwaysApprovedCategoryIds,
        alwaysManualCategoryIds: event.alwaysManualCategoryIds,
      ),
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success():
        emit(
          state.copyWith(
            saving: false,
            notice: 'Reglas de aprobación guardadas.',
            noticeNonce: state.noticeNonce + 1,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            saving: false,
            notice: UserErrorMessage.from(error),
            noticeNonce: state.noticeNonce + 1,
          ),
        );
    }
  }

  List<Map<String, dynamic>> _mapList(List<dynamic> items) {
    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}
