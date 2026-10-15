import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../../shared/lookup/business_lookup_hit.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../../../kids_v2/presentation/controllers/kids_shield_controller.dart';

sealed class KidPayForMeRequestEvent {
  const KidPayForMeRequestEvent();
}

final class KidPayForMeRequestStarted extends KidPayForMeRequestEvent {
  const KidPayForMeRequestStarted({this.businessId});

  final String? businessId;
}

final class KidPayForMeRequestPickCommerce extends KidPayForMeRequestEvent {
  const KidPayForMeRequestPickCommerce(this.commerce);

  final BusinessLookupHit commerce;
}

final class KidPayForMeRequestSelectTutor extends KidPayForMeRequestEvent {
  const KidPayForMeRequestSelectTutor(this.code);

  final String? code;
}

final class KidPayForMeRequestAcceptAdmission extends KidPayForMeRequestEvent {
  const KidPayForMeRequestAcceptAdmission(this.accepted);

  final bool accepted;
}

final class KidPayForMeRequestPreview extends KidPayForMeRequestEvent {
  const KidPayForMeRequestPreview({
    required this.amountText,
    required this.commerceId,
  });

  final String amountText;
  final int? commerceId;
}

final class KidPayForMeRequestSubmit extends KidPayForMeRequestEvent {
  const KidPayForMeRequestSubmit({
    required this.amount,
    required this.commerceId,
    required this.description,
  });

  final double amount;
  final int commerceId;
  final String description;
}

enum KidPayForMeRequestStatus { initial, ready, submitting, created, failure }

class KidPayForMeRequestState {
  const KidPayForMeRequestState({
    this.status = KidPayForMeRequestStatus.initial,
    this.loadingMeta = true,
    this.previewing = false,
    this.tutors = const [],
    this.selectedTutorCode,
    this.familyConversationId,
    this.currency = 'COP',
    this.country = 'CO',
    this.pickedCommerce,
    this.shield,
    this.errorMessage,
    this.admissionAccepted = false,
    this.createdRequestId,
    this.idempotencyKey = '',
    this.initialBusinessId,
  });

  final KidPayForMeRequestStatus status;
  final bool loadingMeta;
  final bool previewing;
  final List<Map<String, dynamic>> tutors;
  final String? selectedTutorCode;
  final int? familyConversationId;
  final String currency;
  final String country;
  final BusinessLookupHit? pickedCommerce;
  final KidsShieldState? shield;
  final String? errorMessage;
  final bool admissionAccepted;
  final int? createdRequestId;
  final String idempotencyKey;
  final String? initialBusinessId;

  int? get commerceId =>
      int.tryParse(pickedCommerce?.id ?? initialBusinessId ?? '');

  KidPayForMeRequestState copyWith({
    KidPayForMeRequestStatus? status,
    bool? loadingMeta,
    bool? previewing,
    List<Map<String, dynamic>>? tutors,
    String? selectedTutorCode,
    int? familyConversationId,
    String? currency,
    String? country,
    BusinessLookupHit? pickedCommerce,
    KidsShieldState? shield,
    String? errorMessage,
    bool? admissionAccepted,
    int? createdRequestId,
    String? idempotencyKey,
    String? initialBusinessId,
    bool clearError = false,
    bool clearShield = false,
    bool clearTutor = false,
  }) {
    return KidPayForMeRequestState(
      status: status ?? this.status,
      loadingMeta: loadingMeta ?? this.loadingMeta,
      previewing: previewing ?? this.previewing,
      tutors: tutors ?? this.tutors,
      selectedTutorCode: clearTutor
          ? null
          : selectedTutorCode ?? this.selectedTutorCode,
      familyConversationId: familyConversationId ?? this.familyConversationId,
      currency: currency ?? this.currency,
      country: country ?? this.country,
      pickedCommerce: pickedCommerce ?? this.pickedCommerce,
      shield: clearShield ? null : shield ?? this.shield,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      admissionAccepted: admissionAccepted ?? this.admissionAccepted,
      createdRequestId: createdRequestId ?? this.createdRequestId,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      initialBusinessId: initialBusinessId ?? this.initialBusinessId,
    );
  }
}

class KidPayForMeRequestBloc
    extends Bloc<KidPayForMeRequestEvent, KidPayForMeRequestState> {
  KidPayForMeRequestBloc(this._kidMe, this._kids)
    : super(const KidPayForMeRequestState()) {
    on<KidPayForMeRequestStarted>(_onStarted);
    on<KidPayForMeRequestPickCommerce>(_onPick);
    on<KidPayForMeRequestSelectTutor>(
      (event, emit) =>
          emit(state.copyWith(selectedTutorCode: event.code, clearTutor: event.code == null)),
    );
    on<KidPayForMeRequestAcceptAdmission>(
      (event, emit) => emit(state.copyWith(admissionAccepted: event.accepted)),
    );
    on<KidPayForMeRequestPreview>(_onPreview, transformer: restartable());
    on<KidPayForMeRequestSubmit>(_onSubmit, transformer: droppable());
  }

  final KidMeRepository _kidMe;
  final KidsRepository _kids;

  Future<void> _onStarted(
    KidPayForMeRequestStarted event,
    Emitter<KidPayForMeRequestState> emit,
  ) async {
    emit(
      state.copyWith(
        initialBusinessId: event.businessId,
        idempotencyKey: IdempotencyKey.generate('kid-pinduck'),
        loadingMeta: true,
      ),
    );
    final profileResult = await _kidMe.profile();
    final tutorsResult = await _kidMe.tutors();
    final familyChatResult = await _kidMe.familyChat();
    if (isClosed || emit.isDone) return;
    var country = state.country;
    var currency = state.currency;
    profileResult.when(
      success: (profile) {
        final code = profile.countryCode.trim().toUpperCase();
        country = code.isNotEmpty ? code : 'CO';
        currency = CountryRegistration.currencyForCountry(country);
      },
      failure: (_) {},
    );
    var tutors = state.tutors;
    String? selected = state.selectedTutorCode;
    tutorsResult.when(
      success: (items) {
        tutors = items;
        if (items.isNotEmpty) {
          final primary = items.cast<Map<String, dynamic>>().firstWhere(
            (item) => item['isPrimaryGuardian'] == true,
            orElse: () => items.first,
          );
          final code = '${primary['ciervoUserCode'] ?? ''}'.trim();
          selected = code.isEmpty ? null : code;
        }
      },
      failure: (_) {},
    );
    var conversationId = state.familyConversationId;
    familyChatResult.when(
      success: (conversation) =>
          conversationId = int.tryParse(conversation.id),
      failure: (_) {},
    );
    emit(
      state.copyWith(
        status: KidPayForMeRequestStatus.ready,
        loadingMeta: false,
        country: country,
        currency: currency,
        tutors: tutors,
        selectedTutorCode: selected,
        familyConversationId: conversationId,
      ),
    );
  }

  void _onPick(
    KidPayForMeRequestPickCommerce event,
    Emitter<KidPayForMeRequestState> emit,
  ) {
    emit(state.copyWith(pickedCommerce: event.commerce));
  }

  Future<void> _onPreview(
    KidPayForMeRequestPreview event,
    Emitter<KidPayForMeRequestState> emit,
  ) async {
    final amount = double.tryParse(event.amountText.replaceAll(',', '').trim());
    if (event.commerceId == null || amount == null || amount <= 0) {
      emit(state.copyWith(clearShield: true, previewing: false));
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (isClosed || emit.isDone) return;
    emit(state.copyWith(previewing: true, clearError: true));
    try {
      final location = await getIt<LocationService>().currentLocation();
      final result = await KidsShieldController(_kids).previewPaymentRequest(
        commerceId: event.commerceId!,
        amount: amount,
        currency: state.currency,
        latitude: location.latitude,
        longitude: location.longitude,
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (shield) => emit(
          state.copyWith(
            shield: shield,
            previewing: false,
            errorMessage: shield.rejected ? shield.decision.uiMessage : null,
            clearError: !shield.rejected,
            admissionAccepted: shield.decision.admissionReservation
                ? state.admissionAccepted
                : false,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            previewing: false,
            clearShield: true,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          previewing: false,
          clearShield: true,
          errorMessage:
              'Necesitamos tu ubicación para validar el comercio. '
              '${UserErrorMessage.from(error)}',
        ),
      );
    }
  }

  Future<void> _onSubmit(
    KidPayForMeRequestSubmit event,
    Emitter<KidPayForMeRequestState> emit,
  ) async {
    emit(
      state.copyWith(
        status: KidPayForMeRequestStatus.submitting,
        clearError: true,
      ),
    );
    try {
      final location = await getIt<LocationService>().currentLocation();
      final result = await _kids.createPaymentRequest(
        PayForMeCommand(
          businessId: event.commerceId,
          amount: event.amount,
          idempotencyKey: state.idempotencyKey,
          description: event.description,
          currency: state.currency,
          payerCiervoUserCode: state.selectedTutorCode,
          chatConversationId: state.familyConversationId,
          latitude: location.latitude,
          longitude: location.longitude,
        ),
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (created) => emit(
          state.copyWith(
            status: KidPayForMeRequestStatus.created,
            createdRequestId: created.id,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: KidPayForMeRequestStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } catch (error) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          status: KidPayForMeRequestStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      );
    }
  }
}
