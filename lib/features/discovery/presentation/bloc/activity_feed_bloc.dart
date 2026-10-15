import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../data/repositories/activity_feed_repository.dart';
import '../../domain/entities/activity_feed_item.dart';
import '../../../safety/data/models/safety_models.dart';
import '../../../safety/data/services/safety_filter_cache.dart';

sealed class ActivityFeedEvent {
  const ActivityFeedEvent();
}

final class ActivityFeedStarted extends ActivityFeedEvent {
  const ActivityFeedStarted();
}

enum ActivityFeedStatus { loading, ready, failure }

class ActivityFeedState {
  const ActivityFeedState({
    this.status = ActivityFeedStatus.loading,
    this.items = const [],
    this.errorMessage,
  });

  final ActivityFeedStatus status;
  final List<ActivityFeedItem> items;
  final String? errorMessage;

  ActivityFeedState copyWith({
    ActivityFeedStatus? status,
    List<ActivityFeedItem>? items,
    String? errorMessage,
  }) {
    return ActivityFeedState(
      status: status ?? this.status,
      items: items ?? this.items,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class ActivityFeedBloc extends Bloc<ActivityFeedEvent, ActivityFeedState> {
  ActivityFeedBloc(this._repository) : super(const ActivityFeedState()) {
    on<ActivityFeedStarted>(_onStarted);
  }

  final ActivityFeedRepository _repository;

  Future<void> _onStarted(
    ActivityFeedStarted event,
    Emitter<ActivityFeedState> emit,
  ) async {
    emit(const ActivityFeedState());
    final result = await _repository.feed();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (value) {
        final cache = getIt<SafetyFilterCache>();
        emit(
          ActivityFeedState(
            status: ActivityFeedStatus.ready,
            items: value.where((item) => !_isBlocked(cache, item)).toList(),
          ),
        );
      },
      failure: (error) => emit(
        ActivityFeedState(
          status: ActivityFeedStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  bool _isBlocked(SafetyFilterCache cache, ActivityFeedItem item) {
    if (item.businessId != null &&
        cache.isContentBlocked(
          ReportTargetType.business,
          '${item.businessId}',
        )) {
      return true;
    }
    if (item.eventId != null &&
        cache.isContentBlocked(ReportTargetType.event, '${item.eventId}')) {
      return true;
    }
    if (item.productId != null &&
        cache.isContentBlocked(ReportTargetType.post, '${item.productId}')) {
      return true;
    }
    if (item.promotionId != null &&
        cache.isContentBlocked(
          ReportTargetType.promotion,
          '${item.promotionId}',
        )) {
      return true;
    }
    return false;
  }
}
