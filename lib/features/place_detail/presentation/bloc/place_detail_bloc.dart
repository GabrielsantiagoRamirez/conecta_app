import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/location/app_location.dart';
import '../../../../core/result/result.dart';
import '../../../chat/domain/entities/chat_conversation.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../kids/domain/entities/child_profile.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../../location/data/client_location_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../data/business_detail_repository.dart';
import '../../data/review_repository.dart';

sealed class PlaceDetailEvent {
  const PlaceDetailEvent();
}

final class PlaceDetailStarted extends PlaceDetailEvent {
  const PlaceDetailStarted({
    required this.placeId,
    required this.placeName,
    this.placeCountry,
    this.placeCity,
  });

  final String placeId;
  final String placeName;
  final String? placeCountry;
  final String? placeCity;
}

final class PlaceDetailReload extends PlaceDetailEvent {
  const PlaceDetailReload({this.silent = false});

  final bool silent;
}

final class PlaceDetailShareCommerce extends PlaceDetailEvent {
  const PlaceDetailShareCommerce({
    required this.targetUserId,
    required this.businessId,
    required this.message,
    required this.recipientName,
  });

  final int targetUserId;
  final int businessId;
  final String message;
  final String recipientName;
}

final class PlaceDetailAddAllowedBusiness extends PlaceDetailEvent {
  const PlaceDetailAddAllowedBusiness({
    required this.childId,
    required this.businessId,
    required this.childFirstName,
  });

  final String childId;
  final int businessId;
  final String childFirstName;
}

final class PlaceDetailOpenChat extends PlaceDetailEvent {
  const PlaceDetailOpenChat();
}

final class PlaceDetailSaveReview extends PlaceDetailEvent {
  const PlaceDetailSaveReview({
    required this.businessId,
    required this.rating,
    required this.comment,
    this.reviewId,
    this.sourceType,
    this.sourceId,
  });

  final int businessId;
  final int? reviewId;
  final String? sourceType;
  final int? sourceId;
  final int rating;
  final String comment;
}

enum PlaceDetailStatus { loading, loaded, failure }

enum PlaceDetailEffect {
  none,
  shareSuccess,
  shareFailure,
  associateSuccess,
  associateFailure,
  reviewSuccess,
  reviewFailure,
  chatReady,
  chatFailure,
}

class PlaceDetailState {
  const PlaceDetailState({
    this.status = PlaceDetailStatus.loading,
    this.detail,
    this.deliveryAvailability,
    this.location,
    this.children = const [],
    this.errorMessage,
    this.associatingKid = false,
    this.savingReview = false,
    this.effect = PlaceDetailEffect.none,
    this.notice,
    this.conversation,
    this.signal = 0,
  });

  final PlaceDetailStatus status;
  final BusinessPublicDetail? detail;
  final DeliveryAvailability? deliveryAvailability;
  final AppLocation? location;
  final List<ChildProfile> children;
  final String? errorMessage;
  final bool associatingKid;
  final bool savingReview;
  final PlaceDetailEffect effect;
  final String? notice;
  final ChatConversation? conversation;
  final int signal;

  bool get isLoading => status == PlaceDetailStatus.loading;

  PlaceDetailState copyWith({
    PlaceDetailStatus? status,
    BusinessPublicDetail? detail,
    DeliveryAvailability? deliveryAvailability,
    AppLocation? location,
    List<ChildProfile>? children,
    String? errorMessage,
    bool? associatingKid,
    bool? savingReview,
    PlaceDetailEffect? effect,
    String? notice,
    ChatConversation? conversation,
    int? signal,
    bool clearDetail = false,
    bool clearDelivery = false,
    bool clearLocation = false,
    bool clearError = false,
    bool clearNotice = false,
    bool clearConversation = false,
  }) {
    return PlaceDetailState(
      status: status ?? this.status,
      detail: clearDetail ? null : detail ?? this.detail,
      deliveryAvailability: clearDelivery
          ? null
          : deliveryAvailability ?? this.deliveryAvailability,
      location: clearLocation ? null : location ?? this.location,
      children: children ?? this.children,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      associatingKid: associatingKid ?? this.associatingKid,
      savingReview: savingReview ?? this.savingReview,
      effect: effect ?? this.effect,
      notice: clearNotice ? null : notice ?? this.notice,
      conversation: clearConversation
          ? null
          : conversation ?? this.conversation,
      signal: signal ?? this.signal,
    );
  }
}

class PlaceDetailBloc extends Bloc<PlaceDetailEvent, PlaceDetailState> {
  PlaceDetailBloc({
    required KidsRepository kids,
    required ProfileRepository profile,
    required ClientLocationRepository location,
    required BusinessDetailRepository detail,
    required ChatRepository chat,
    required ReviewRepository reviews,
  }) : _kids = kids,
       _profile = profile,
       _location = location,
       _detail = detail,
       _chat = chat,
       _reviews = reviews,
       super(const PlaceDetailState()) {
    on<PlaceDetailStarted>(_onStarted);
    on<PlaceDetailReload>(_onReload);
    on<PlaceDetailShareCommerce>(_onShare, transformer: droppable());
    on<PlaceDetailAddAllowedBusiness>(_onAddAllowed, transformer: droppable());
    on<PlaceDetailOpenChat>(_onOpenChat, transformer: droppable());
    on<PlaceDetailSaveReview>(_onSaveReview, transformer: droppable());
  }

  final KidsRepository _kids;
  final ProfileRepository _profile;
  final ClientLocationRepository _location;
  final BusinessDetailRepository _detail;
  final ChatRepository _chat;
  final ReviewRepository _reviews;

  String _placeId = '';
  String _placeName = '';
  String? _placeCountry;
  String? _placeCity;

  Future<void> _onStarted(
    PlaceDetailStarted event,
    Emitter<PlaceDetailState> emit,
  ) async {
    _placeId = event.placeId;
    _placeName = event.placeName;
    _placeCountry = event.placeCountry;
    _placeCity = event.placeCity;
    await _load(emit, silent: false, includeChildren: true);
  }

  Future<void> _onReload(
    PlaceDetailReload event,
    Emitter<PlaceDetailState> emit,
  ) => _load(emit, silent: event.silent, includeChildren: false);

  Future<void> _load(
    Emitter<PlaceDetailState> emit, {
    required bool silent,
    required bool includeChildren,
  }) async {
    if (!silent) {
      emit(state.copyWith(status: PlaceDetailStatus.loading, clearError: true));
    }
    final childrenFuture = includeChildren ? _kids.children() : null;
    final profileResult = await _profile.getMe();
    if (isClosed || emit.isDone) return;
    final profileCountry = profileResult.when(
      success: (profile) => (profile.countryCode ?? '').trim().toUpperCase(),
      failure: (_) => '',
    );
    final profileCity = profileResult.when(
      success: (profile) => (profile.city ?? '').trim(),
      failure: (_) => '',
    );
    final placeCountry = (_placeCountry ?? '').trim().toUpperCase();
    final placeCity = (_placeCity ?? '').trim();
    final countryCode = placeCountry.isNotEmpty
        ? placeCountry
        : (profileCountry.isNotEmpty ? profileCountry : '');
    final city = placeCity.isNotEmpty
        ? placeCity
        : (profileCity.isNotEmpty
              ? profileCity
              : (countryCode.isNotEmpty
                    ? CountryRegistration.contextForCode(countryCode).city
                    : ''));

    Result<AppLocation?> locationResult;
    if (city.isNotEmpty && countryCode.isNotEmpty) {
      locationResult = await _location.syncForRecommendations(
        city: city,
        countryCode: countryCode,
      );
    } else {
      locationResult = const Success(null);
    }
    if (isClosed || emit.isDone) return;
    final location = locationResult.when(
      success: (value) => value,
      failure: (_) => null,
    );
    final detailResult = await _detail.publicDetail(
      _placeId,
      location: location,
    );
    if (isClosed || emit.isDone) return;
    final availabilityResult = await _detail.deliveryAvailability(
      _placeId,
      location: location,
    );
    if (isClosed || emit.isDone) return;

    List<ChildProfile>? children;
    if (childrenFuture != null) {
      final childrenResult = await childrenFuture;
      if (isClosed || emit.isDone) return;
      children = childrenResult.when(
        success: (items) => items.where((child) => child.isActive).toList(),
        failure: (_) => state.children,
      );
    }

    detailResult.when(
      success: (detail) {
        availabilityResult.when(
          success: (availability) => emit(
            state.copyWith(
              status: PlaceDetailStatus.loaded,
              detail: detail,
              deliveryAvailability: availability,
              location: location,
              clearLocation: location == null,
              children: children,
              clearError: true,
            ),
          ),
          failure: (_) => emit(
            state.copyWith(
              status: PlaceDetailStatus.loaded,
              detail: detail,
              location: location,
              clearLocation: location == null,
              children: children,
              clearDelivery: true,
              clearError: true,
            ),
          ),
        );
      },
      failure: (error) => emit(
        state.copyWith(
          status: PlaceDetailStatus.failure,
          errorMessage: UserErrorMessage.from(error),
          location: location,
          clearLocation: location == null,
          children: children,
        ),
      ),
    );
  }

  Future<void> _onShare(
    PlaceDetailShareCommerce event,
    Emitter<PlaceDetailState> emit,
  ) async {
    final result = await _chat.shareCommerce(
      targetUserId: event.targetUserId,
      businessId: event.businessId,
      message: event.message,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          effect: PlaceDetailEffect.shareSuccess,
          notice: 'Enviado a ${event.recipientName}.',
          signal: state.signal + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          effect: PlaceDetailEffect.shareFailure,
          notice: UserErrorMessage.from(error),
          signal: state.signal + 1,
        ),
      ),
    );
  }

  Future<void> _onAddAllowed(
    PlaceDetailAddAllowedBusiness event,
    Emitter<PlaceDetailState> emit,
  ) async {
    emit(state.copyWith(associatingKid: true));
    final result = await _kids.addAllowedBusiness(
      event.childId,
      event.businessId,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          associatingKid: false,
          effect: PlaceDetailEffect.associateSuccess,
          notice: 'Comercio asociado a ${event.childFirstName}.',
          signal: state.signal + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          associatingKid: false,
          effect: PlaceDetailEffect.associateFailure,
          notice: UserErrorMessage.from(error),
          signal: state.signal + 1,
        ),
      ),
    );
  }

  Future<void> _onOpenChat(
    PlaceDetailOpenChat event,
    Emitter<PlaceDetailState> emit,
  ) async {
    final businessId = int.tryParse(_placeId);
    if (businessId == null) {
      emit(
        state.copyWith(
          effect: PlaceDetailEffect.chatFailure,
          notice: 'No pudimos identificar este negocio.',
          clearConversation: true,
          signal: state.signal + 1,
        ),
      );
      return;
    }
    final existingResult = await _chat.conversations();
    if (isClosed || emit.isDone) return;
    final existing = existingResult.when(
      success: (items) => items
          .where((conversation) => conversation.businessId == businessId)
          .firstOrNull,
      failure: (_) => null,
    );
    final result = existing == null
        ? await _chat.createBusinessConversation(
            businessId: businessId,
            title: _placeName,
          )
        : Success(existing);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (conversation) => emit(
        state.copyWith(
          effect: PlaceDetailEffect.chatReady,
          conversation: conversation,
          clearNotice: true,
          signal: state.signal + 1,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          effect: PlaceDetailEffect.chatFailure,
          notice: UserErrorMessage.from(error),
          clearConversation: true,
          signal: state.signal + 1,
        ),
      ),
    );
  }

  Future<void> _onSaveReview(
    PlaceDetailSaveReview event,
    Emitter<PlaceDetailState> emit,
  ) async {
    emit(state.copyWith(savingReview: true));
    final result = event.reviewId == null
        ? await _reviews.create(
            businessId: event.businessId,
            sourceType: event.sourceType,
            sourceId: event.sourceId,
            rating: event.rating,
            comment: event.comment,
          )
        : await _reviews.update(
            reviewId: event.reviewId!,
            businessId: event.businessId,
            sourceType: event.sourceType,
            sourceId: event.sourceId,
            rating: event.rating,
            comment: event.comment,
          );
    if (isClosed || emit.isDone) return;
    await result.when(
      success: (_) async {
        if (isClosed || emit.isDone) return;
        await _load(emit, silent: true, includeChildren: false);
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            savingReview: false,
            effect: PlaceDetailEffect.reviewSuccess,
            notice: event.reviewId == null
                ? 'Reseña enviada. ¡Gracias por tu opinión!'
                : 'Reseña actualizada.',
            signal: state.signal + 1,
          ),
        );
      },
      failure: (error) async {
        if (isClosed || emit.isDone) return;
        emit(
          state.copyWith(
            savingReview: false,
            effect: PlaceDetailEffect.reviewFailure,
            notice: UserErrorMessage.from(error),
            signal: state.signal + 1,
          ),
        );
      },
    );
  }
}
