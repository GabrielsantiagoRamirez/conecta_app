// ignore_for_file: unnecessary_underscores

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/sync/home_feed_refresh.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../bonuses/presentation/pages/bonus_detail_page.dart';
import '../../../home/domain/entities/home_place.dart';
import '../../../media/presentation/authenticated_media_image.dart';
import '../../../place_detail/presentation/pages/place_detail_page.dart';
import '../../domain/entities/paid_campaign.dart';
import '../../domain/repositories/campaigns_repository.dart';
import '../bloc/paid_campaign_bloc.dart';

class PaidCampaignBannerSection extends StatelessWidget {
  const PaidCampaignBannerSection({
    this.country,
    this.city,
    this.businessId,
    this.compactTitle,
    super.key,
  });

  final String? country;
  final String? city;
  final String? businessId;
  final String? compactTitle;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaidCampaignBloc(
        getIt<CampaignsRepository>(),
        getIt<LocationService>(),
      )..add(
        PaidCampaignLoad(
          country: country,
          city: city,
          businessId: businessId,
        ),
      ),
      child: _PaidCampaignBannerView(
        country: country,
        city: city,
        businessId: businessId,
        compactTitle: compactTitle,
      ),
    );
  }
}

class _PaidCampaignBannerView extends StatefulWidget {
  const _PaidCampaignBannerView({
    this.country,
    this.city,
    this.businessId,
    this.compactTitle,
  });

  final String? country;
  final String? city;
  final String? businessId;
  final String? compactTitle;

  @override
  State<_PaidCampaignBannerView> createState() =>
      _PaidCampaignBannerViewState();
}

class _PaidCampaignBannerViewState extends State<_PaidCampaignBannerView> {
  late VoidCallback _onExternalRefresh;

  @override
  void initState() {
    super.initState();
    _onExternalRefresh = () => context.read<PaidCampaignBloc>().add(
      PaidCampaignLoad(
        country: widget.country,
        city: widget.city,
        businessId: widget.businessId,
      ),
    );
    HomeFeedRefresh.instance.addListener(_onExternalRefresh);
  }

  @override
  void dispose() {
    HomeFeedRefresh.instance.removeListener(_onExternalRefresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<PaidCampaignBloc, PaidCampaignState>(
    builder: (context, state) {
      if (state.loading) {
        return const SizedBox.shrink();
      }
      final items = state.campaigns;
      if (items.isEmpty) return const SizedBox.shrink();

      final title = widget.compactTitle ?? 'Campañas destacadas';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, index) => _CampaignBanner(
                campaign: items[index],
                onTap: () => _open(context, items[index]),
              ),
            ),
          ),
        ],
      );
    },
  );

  Future<void> _open(BuildContext context, PaidCampaign campaign) async {
    context.read<PaidCampaignBloc>().add(PaidCampaignOpen(campaign.id));

    // Banner → productos/promos del establecimiento en Marketplace.
    final businessId = int.tryParse(campaign.businessId ?? '');
    if (businessId != null && businessId > 0) {
      context.push('/marketplace/stores/$businessId');
      return;
    }

    if ((campaign.promotionId ?? '').isNotEmpty) {
      final promoId = int.tryParse(campaign.promotionId!);
      if (promoId != null) {
        context.push('/marketplace/promos/$promoId');
        return;
      }
    }

    if ((campaign.bonusId ?? '').isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => BonusDetailPage(bonusId: campaign.bonusId!),
        ),
      );
      return;
    }

    if ((campaign.businessId ?? '').isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlaceDetailPage(
            place: HomePlace(
              id: campaign.businessId!,
              name: campaign.businessName ?? 'Comercio',
              category: 'Experiencia',
              rating: 0,
              priceLevel: '',
              distanceKm: campaign.distanceKm ?? 0,
              matchPercent: 0,
              imageUrl: campaign.imageUrl,
              city: campaign.city,
              countryCode: campaign.country,
            ),
          ),
        ),
      );
    }
  }
}

class _CampaignBanner extends StatelessWidget {
  const _CampaignBanner({required this.campaign, required this.onTap});

  final PaidCampaign campaign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 280,
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: CiervoCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (campaign.imageUrl.isNotEmpty)
                AuthenticatedMediaImage(
                  mediaId: campaign.imageUrl,
                  thumbnail: true,
                  fit: BoxFit.cover,
                )
              else
                const ColoredBox(color: AppColors.surfaceHigh),
              ColoredBox(color: Colors.black.withValues(alpha: 0.45)),
              if ((campaign.promotionId ?? '').isNotEmpty ||
                  (campaign.bonusId ?? '').isNotEmpty)
                const Positioned(
                  top: 12,
                  right: 12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0xFFE8B931),
                      borderRadius: BorderRadius.all(Radius.circular(8)),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Text(
                        'Promo vigente',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Patrocinado',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      campaign.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.titleMedium?.copyWith(color: Colors.white),
                    ),
                    if ((campaign.businessName ?? '').isNotEmpty)
                      Text(
                        campaign.businessName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: Colors.white70),
                      ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Icon(
                          Icons.storefront_outlined,
                          size: 14,
                          color: AppColors.primary.withValues(alpha: 0.95),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Ver productos en promo',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                    if (campaign.description.isNotEmpty)
                      Text(
                        campaign.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: Colors.white70),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
