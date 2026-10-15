// ignore_for_file: unnecessary_underscores

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/experience/experience_mode_bloc.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/sync/home_feed_refresh.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../discovery/data/repositories/business_categories_repository.dart';
import '../../../home/domain/entities/home_place.dart';
import '../../../home/presentation/widgets/home_place_card.dart';
import '../../../place_detail/presentation/pages/place_detail_page.dart';
import '../../domain/repositories/favorites_repository.dart';
import '../bloc/favorites_bloc.dart';
import '../pages/favorites_page.dart';
import 'favorite_counts_badge.dart';

class HomeFavoritesSection extends StatelessWidget {
  const HomeFavoritesSection({this.country, this.city, super.key});

  final String? country;
  final String? city;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FavoritesBloc(
        getIt<FavoritesRepository>(),
        getIt<BusinessCategoriesRepository>(),
        getIt<LocationService>(),
      )..add(FavoritesPreviewLoad(country: country, city: city)),
      child: _HomeFavoritesBody(country: country, city: city),
    );
  }
}

class _HomeFavoritesBody extends StatefulWidget {
  const _HomeFavoritesBody({this.country, this.city});

  final String? country;
  final String? city;

  @override
  State<_HomeFavoritesBody> createState() => _HomeFavoritesBodyState();
}

class _HomeFavoritesBodyState extends State<_HomeFavoritesBody> {
  late final VoidCallback _onExternalRefresh;

  @override
  void initState() {
    super.initState();
    _onExternalRefresh = () {
      if (!mounted) return;
      context.read<FavoritesBloc>().add(
        FavoritesPreviewLoad(country: widget.country, city: widget.city),
      );
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HomeFeedRefresh.instance.addListener(_onExternalRefresh);
    });
  }

  @override
  void didUpdateWidget(covariant _HomeFavoritesBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.country != widget.country || oldWidget.city != widget.city) {
      context.read<FavoritesBloc>().add(
        FavoritesPreviewLoad(country: widget.country, city: widget.city),
      );
    }
  }

  @override
  void dispose() {
    HomeFeedRefresh.instance.removeListener(_onExternalRefresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FavoritesBloc, FavoritesState>(
      builder: (context, state) {
        if (state.status != FavoritesStatus.loaded) {
          return const SizedBox.shrink();
        }
        final items = state.items;
        if (items.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tus favoritos',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FavoritesPage(),
                    ),
                  ),
                  child: const Text('Ver todos'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 200,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final favorite = items[index];
                  final place = HomePlace(
                    id: favorite.businessId,
                    name: favorite.name,
                    category: favorite.category,
                    rating: favorite.rating,
                    priceLevel: favorite.priceLevel,
                    distanceKm: favorite.distanceKm,
                    matchPercent: 0,
                    imageUrl: favorite.imageUrl,
                    businessCategoryId: favorite.businessCategoryId,
                    isFavorite: true,
                    city: favorite.city,
                    countryCode: favorite.country,
                  );
                  return SizedBox(
                    width: 280,
                    child: Stack(
                      children: [
                        HomePlaceCard(
                          place: place,
                          mode: context.watch<ExperienceModeBloc>().state.mode,
                          isFavorite: true,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PlaceDetailPage(place: place),
                            ),
                          ),
                        ),
                        Positioned(
                          right: AppSpacing.sm,
                          bottom: 48,
                          child: FavoriteCountsBadge(
                            bonuses: favorite.activeBonusesCount,
                            campaigns: favorite.activeCampaignsCount,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
