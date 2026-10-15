import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../domain/entities/kid_parental_rules.dart';
import '../../domain/repositories/family_payments_repository.dart';

sealed class KidMerchantRulesEvent {
  const KidMerchantRulesEvent();
}

final class KidMerchantRulesStarted extends KidMerchantRulesEvent {
  const KidMerchantRulesStarted();
}

final class KidMerchantRulesSearchRequested extends KidMerchantRulesEvent {
  const KidMerchantRulesSearchRequested(this.query);

  final String query;
}

final class KidMerchantRulesAllowBusiness extends KidMerchantRulesEvent {
  const KidMerchantRulesAllowBusiness(this.businessId);

  final String businessId;
}

final class KidMerchantRulesSaveRequested extends KidMerchantRulesEvent {
  const KidMerchantRulesSaveRequested(this.rules);

  final KidMerchantRules rules;
}

enum KidMerchantRulesStatus { initial, loading, ready, failure }

class KidMerchantRulesState {
  const KidMerchantRulesState({
    this.status = KidMerchantRulesStatus.initial,
    this.saving = false,
    this.searching = false,
    this.rules = const KidMerchantRules(),
    this.categories = const [],
    this.searchResults = const [],
    this.formNonce = 0,
    this.allowedBusinessId,
    this.allowNonce = 0,
    this.errorMessage,
    this.notice,
    this.noticeNonce = 0,
  });

  final KidMerchantRulesStatus status;
  final bool saving;
  final bool searching;
  final KidMerchantRules rules;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> searchResults;
  final int formNonce;
  final String? allowedBusinessId;
  final int allowNonce;
  final String? errorMessage;
  final String? notice;
  final int noticeNonce;

  KidMerchantRulesState copyWith({
    KidMerchantRulesStatus? status,
    bool? saving,
    bool? searching,
    KidMerchantRules? rules,
    List<Map<String, dynamic>>? categories,
    List<Map<String, dynamic>>? searchResults,
    int? formNonce,
    String? allowedBusinessId,
    int? allowNonce,
    String? errorMessage,
    String? notice,
    int? noticeNonce,
    bool clearError = false,
    bool clearNotice = false,
  }) {
    return KidMerchantRulesState(
      status: status ?? this.status,
      saving: saving ?? this.saving,
      searching: searching ?? this.searching,
      rules: rules ?? this.rules,
      categories: categories ?? this.categories,
      searchResults: searchResults ?? this.searchResults,
      formNonce: formNonce ?? this.formNonce,
      allowedBusinessId: allowedBusinessId ?? this.allowedBusinessId,
      allowNonce: allowNonce ?? this.allowNonce,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      notice: clearNotice ? null : notice ?? this.notice,
      noticeNonce: noticeNonce ?? this.noticeNonce,
    );
  }
}

class KidMerchantRulesBloc
    extends Bloc<KidMerchantRulesEvent, KidMerchantRulesState> {
  KidMerchantRulesBloc(this._family, this._kids, this.kidId)
    : super(const KidMerchantRulesState()) {
    on<KidMerchantRulesStarted>(_onStarted);
    on<KidMerchantRulesSearchRequested>(_onSearch, transformer: restartable());
    on<KidMerchantRulesAllowBusiness>(_onAllow);
    on<KidMerchantRulesSaveRequested>(_onSave, transformer: droppable());
  }

  final FamilyPaymentsRepository _family;
  final KidsRepository _kids;
  final String kidId;
  int _noticeNonce = 0;
  int _allowNonce = 0;

  Future<void> _onStarted(
    KidMerchantRulesStarted event,
    Emitter<KidMerchantRulesState> emit,
  ) async {
    emit(
      state.copyWith(
        status: KidMerchantRulesStatus.loading,
        clearError: true,
        clearNotice: true,
      ),
    );
    final rules = await _family.kidMerchantRules(kidId);
    if (isClosed || emit.isDone) return;
    final categories = await _kids.allowedCategories(kidId);
    if (isClosed || emit.isDone) return;
    final businesses = await _kids.allowedBusinesses(kidId);
    if (isClosed || emit.isDone) return;

    String? message;
    var loadedRules = state.rules;
    var items = state.categories;
    var results = state.searchResults;
    switch (rules) {
      case Success(:final value):
        loadedRules = value;
      case Failure(:final error):
        message = UserErrorMessage.from(error);
    }
    switch (categories) {
      case Success(:final value):
        items = _mapList(value);
      case Failure(:final error):
        message ??= UserErrorMessage.from(error);
    }
    switch (businesses) {
      case Success(:final value):
        results = _mapList(value);
      case Failure(:final error):
        message ??= UserErrorMessage.from(error);
    }
    if (message != null) {
      emit(
        state.copyWith(
          status: KidMerchantRulesStatus.failure,
          saving: false,
          errorMessage: message,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        status: KidMerchantRulesStatus.ready,
        saving: false,
        rules: loadedRules,
        categories: items,
        searchResults: results,
        formNonce: state.formNonce + 1,
        clearError: true,
      ),
    );
  }

  Future<void> _onSearch(
    KidMerchantRulesSearchRequested event,
    Emitter<KidMerchantRulesState> emit,
  ) async {
    final query = event.query.trim();
    if (query.isEmpty) return;
    emit(state.copyWith(searching: true, clearNotice: true));
    final result = await _kids.businessCandidates(kidId, query: query);
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success(:final value):
        emit(state.copyWith(searching: false, searchResults: _mapList(value)));
      case Failure(:final error):
        emit(
          state.copyWith(
            searching: false,
            notice: UserErrorMessage.from(error),
            noticeNonce: ++_noticeNonce,
          ),
        );
    }
  }

  Future<void> _onAllow(
    KidMerchantRulesAllowBusiness event,
    Emitter<KidMerchantRulesState> emit,
  ) async {
    final businessId = int.tryParse(event.businessId);
    String? notice;
    if (businessId != null) {
      final result = await _kids.addAllowedBusiness(kidId, businessId);
      if (isClosed || emit.isDone) return;
      if (result case Failure(:final error)) {
        notice = UserErrorMessage.from(error);
      }
    }
    emit(
      state.copyWith(
        allowedBusinessId: event.businessId,
        allowNonce: ++_allowNonce,
        notice: notice,
        noticeNonce: notice == null ? state.noticeNonce : ++_noticeNonce,
        clearNotice: notice == null,
      ),
    );
  }

  Future<void> _onSave(
    KidMerchantRulesSaveRequested event,
    Emitter<KidMerchantRulesState> emit,
  ) async {
    emit(state.copyWith(saving: true, clearNotice: true));
    final result = await _family.saveKidMerchantRules(
      kidId: kidId,
      rules: event.rules,
    );
    if (isClosed || emit.isDone) return;
    switch (result) {
      case Success():
        emit(
          state.copyWith(
            saving: false,
            notice: 'Reglas de comercios guardadas.',
            noticeNonce: ++_noticeNonce,
          ),
        );
      case Failure(:final error):
        emit(
          state.copyWith(
            saving: false,
            notice: UserErrorMessage.from(error),
            noticeNonce: ++_noticeNonce,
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
