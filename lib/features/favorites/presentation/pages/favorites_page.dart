import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/experience/experience_mode_bloc.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../discovery/data/repositories/business_categories_repository.dart';
import '../../../home/domain/entities/home_place.dart';
import '../../../home/presentation/widgets/home_place_card.dart';
import '../../../place_detail/presentation/pages/place_detail_page.dart';
import '../../domain/entities/favorite_business.dart';
import '../../domain/entities/favorite_filters.dart';
import '../../domain/repositories/favorites_repository.dart';
import '../bloc/favorites_bloc.dart';
import '../widgets/favorite_counts_badge.dart';

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FavoritesBloc(
        getIt<FavoritesRepository>(),
        getIt<BusinessCategoriesRepository>(),
        getIt<LocationService>(),
      )..add(const FavoritesStarted()),
      child: const _FavoritesView(),
    );
  }
}

class _FavoritesView extends StatefulWidget {
  const _FavoritesView();

  @override
  State<_FavoritesView> createState() => _FavoritesViewState();
}

class _FavoritesViewState extends State<_FavoritesView> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_maybeLoadMore)
      ..dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    final bloc = context.read<FavoritesBloc>();
    final state = bloc.state;
    if (!state.hasMore || state.isLoading || state.loadingMore) return;
    if (_scrollController.position.extentAfter < 420) {
      bloc.add(const FavoritesLoadMore());
    }
  }

  Future<void> _openFilters(FavoritesState state) async {
    final countryController = TextEditingController(
      text: state.filters.country ?? '',
    );
    final cityController = TextEditingController(
      text: state.filters.city ?? '',
    );
    final zoneController = TextEditingController(
      text: state.filters.zone ?? '',
    );
    final radiusController = TextEditingController(
      text: state.filters.radiusKm?.toString() ?? '',
    );
    var sortBy = state.filters.sortBy;
    int? categoryId = state.filters.categoryId;
    final categories = state.categories;

    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: StatefulBuilder(
          builder: (context, setModalState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Filtrar favoritos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: countryController,
                decoration: const InputDecoration(
                  labelText: 'Pais (CO, CL...)',
                ),
              ),
              TextField(
                controller: cityController,
                decoration: const InputDecoration(labelText: 'Ciudad'),
              ),
              TextField(
                controller: zoneController,
                decoration: const InputDecoration(labelText: 'Zona'),
              ),
              TextField(
                controller: radiusController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Radio km'),
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int?>(
                value: categoryId,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Todas'),
                  ),
                  ...categories.map(
                    (category) => DropdownMenuItem<int?>(
                      value: category.id,
                      child: Text(category.name),
                    ),
                  ),
                ],
                onChanged: (value) => setModalState(() => categoryId = value),
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<FavoriteSortBy>(
                value: sortBy,
                decoration: const InputDecoration(labelText: 'Ordenar por'),
                items: FavoriteSortBy.values
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(value.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setModalState(() => sortBy = value);
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Aplicar'),
              ),
            ],
          ),
        ),
      ),
    );

    if (applied != true || !mounted) return;
    context.read<FavoritesBloc>().add(
      FavoritesApplyFilters(
        FavoriteFilters(
          country: _emptyToNull(countryController.text),
          city: _emptyToNull(cityController.text),
          zone: _emptyToNull(zoneController.text),
          categoryId: categoryId,
          radiusKm: double.tryParse(radiusController.text.trim()),
          sortBy: sortBy,
        ),
      ),
    );
  }

  String? _emptyToNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _refresh() async {
    final bloc = context.read<FavoritesBloc>();
    final serial = bloc.state.loadSerial;
    bloc.add(const FavoritesRefresh());
    await bloc.stream.firstWhere((next) => next.loadSerial != serial);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FavoritesBloc, FavoritesState>(
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: const Text('Mis favoritos'),
          actions: [
            IconButton(
              icon: const Icon(Icons.filter_list),
              tooltip: 'Filtros',
              onPressed: () => _openFilters(state),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _refresh,
          color: AppColors.primary,
          child: _body(state),
        ),
      ),
    );
  }

  Widget _body(FavoritesState state) {
    if (state.isLoading || state.status == FavoritesStatus.initial) {
      return const CiervoLoadingState(itemCount: 4);
    }
    if (state.errorMessage != null && state.items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          CiervoErrorState(
            title: 'No pudimos cargar tus favoritos',
            description: state.errorMessage!,
            onRetry: () =>
                context.read<FavoritesBloc>().add(const FavoritesRefresh()),
          ),
        ],
      );
    }
    if (state.items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: const [
          CiervoEmptyState(
            title: 'Sin favoritos',
            description: 'Guarda comercios para encontrarlos rápido después.',
            icon: Icons.favorite_border,
          ),
        ],
      );
    }
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: state.items.length + (state.loadingMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        if (index >= state.items.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        }
        final favorite = state.items[index];
        final place = _placeFrom(favorite);
        return Stack(
          children: [
            HomePlaceCard(
              place: place,
              mode: context.watch<ExperienceModeBloc>().state.mode,
              key: ValueKey(favorite.businessId),
              isFavorite: true,
              onFavoriteChanged: (isFavorite) {
                if (!isFavorite) {
                  context.read<FavoritesBloc>().add(
                    FavoritesItemRemoved(favorite.businessId),
                  );
                }
              },
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PlaceDetailPage(place: place),
                  ),
                );
                if (context.mounted) {
                  context.read<FavoritesBloc>().add(const FavoritesRefresh());
                }
              },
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
        );
      },
    );
  }

  HomePlace _placeFrom(FavoriteBusiness favorite) => HomePlace(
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
}
