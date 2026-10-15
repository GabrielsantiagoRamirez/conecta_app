import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/location/location_service.dart';
import '../../domain/entities/paid_campaign.dart';
import '../../domain/repositories/campaigns_repository.dart';

sealed class PaidCampaignEvent {
  const PaidCampaignEvent();
}

final class PaidCampaignLoad extends PaidCampaignEvent {
  const PaidCampaignLoad({
    this.country,
    this.city,
    this.businessId,
  });

  final String? country;
  final String? city;
  final String? businessId;
}

final class PaidCampaignOpen extends PaidCampaignEvent {
  const PaidCampaignOpen(this.campaignId);

  final String campaignId;
}

class PaidCampaignState {
  const PaidCampaignState({
    this.loading = true,
    this.campaigns = const [],
    this.openSeq = 0,
    this.opened,
  });

  final bool loading;
  final List<PaidCampaign> campaigns;
  final int openSeq;
  final PaidCampaign? opened;

  PaidCampaignState copyWith({
    bool? loading,
    List<PaidCampaign>? campaigns,
    int? openSeq,
    PaidCampaign? opened,
  }) => PaidCampaignState(
    loading: loading ?? this.loading,
    campaigns: campaigns ?? this.campaigns,
    openSeq: openSeq ?? this.openSeq,
    opened: opened ?? this.opened,
  );
}

class PaidCampaignBloc extends Bloc<PaidCampaignEvent, PaidCampaignState> {
  PaidCampaignBloc(this._repository, this._location)
    : super(const PaidCampaignState()) {
    on<PaidCampaignLoad>(_onLoad);
    on<PaidCampaignOpen>(_onOpen);
  }

  final CampaignsRepository _repository;
  final LocationService _location;
  final _viewed = <String>{};

  Future<void> _onLoad(
    PaidCampaignLoad event,
    Emitter<PaidCampaignState> emit,
  ) async {
    emit(state.copyWith(loading: true, campaigns: const []));
    double? lat;
    double? lng;
    try {
      final location = await _location.currentLocation();
      lat = location.latitude;
      lng = location.longitude;
    } catch (_) {}
    if (isClosed || emit.isDone) return;
    final result = await _repository.active(
      CampaignFilters(
        country: event.country,
        city: event.city,
        businessId: event.businessId,
        nearLat: lat,
        nearLng: lng,
        radiusKm: lat == null ? null : 25,
        pageSize: event.businessId == null ? 8 : 4,
      ),
    );
    if (isClosed || emit.isDone) return;
    final items = result.when(
      success: (value) => value.where((campaign) => campaign.isActive).toList(),
      failure: (_) => const <PaidCampaign>[],
    );
    for (final campaign in items) {
      if (_viewed.add(campaign.id)) {
        _repository.registerView(campaign.id);
      }
    }
    emit(state.copyWith(loading: false, campaigns: items));
  }

  Future<void> _onOpen(
    PaidCampaignOpen event,
    Emitter<PaidCampaignState> emit,
  ) async {
    await _repository.registerClick(event.campaignId);
    if (isClosed || emit.isDone) return;
    PaidCampaign? campaign;
    for (final item in state.campaigns) {
      if (item.id == event.campaignId) campaign = item;
    }
    emit(state.copyWith(opened: campaign, openSeq: state.openSeq + 1));
  }
}
