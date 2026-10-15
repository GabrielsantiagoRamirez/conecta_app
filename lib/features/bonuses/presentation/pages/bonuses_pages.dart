// ignore_for_file: unnecessary_underscores

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/sync/home_feed_refresh.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/bonus.dart';
import '../../domain/repositories/bonuses_repository.dart';
import '../bloc/bonuses_bloc.dart';
import '../pages/bonus_detail_page.dart';
import '../widgets/bonus_card.dart';

class HomeBonusesSection extends StatelessWidget {
  const HomeBonusesSection({
    required this.title,
    required this.onlyFavorites,
    this.country,
    this.city,
    super.key,
  });

  final String title;
  final bool onlyFavorites;
  final String? country;
  final String? city;

  BonusesEvent _catalogEvent() => BonusesCatalogStarted(
    BonusFilters(
      country: country,
      city: city,
      onlyFavorites: onlyFavorites,
      activeOnly: true,
      pageSize: 8,
    ),
    withLocation: true,
  );

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          BonusesBloc(getIt<BonusesRepository>())..add(_catalogEvent()),
      child: _HomeBonusesBody(
        title: title,
        onlyFavorites: onlyFavorites,
        country: country,
        city: city,
      ),
    );
  }
}

class _HomeBonusesBody extends StatefulWidget {
  const _HomeBonusesBody({
    required this.title,
    required this.onlyFavorites,
    required this.country,
    required this.city,
  });

  final String title;
  final bool onlyFavorites;
  final String? country;
  final String? city;

  @override
  State<_HomeBonusesBody> createState() => _HomeBonusesBodyState();
}

class _HomeBonusesBodyState extends State<_HomeBonusesBody> {
  late final VoidCallback _onExternalRefresh;

  BonusesEvent _catalogEvent() => BonusesCatalogStarted(
    BonusFilters(
      country: widget.country,
      city: widget.city,
      onlyFavorites: widget.onlyFavorites,
      activeOnly: true,
      pageSize: 8,
    ),
    withLocation: true,
  );

  @override
  void initState() {
    super.initState();
    _onExternalRefresh = () {
      if (!mounted) return;
      context.read<BonusesBloc>().add(_catalogEvent());
    };
    HomeFeedRefresh.instance.addListener(_onExternalRefresh);
  }

  @override
  void dispose() {
    HomeFeedRefresh.instance.removeListener(_onExternalRefresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BonusesBloc, BonusesState>(
      builder: (context, state) {
        if (state.status == BonusesStatus.initial ||
            state.status == BonusesStatus.loading ||
            state.items.isEmpty) {
          return const SizedBox.shrink();
        }
        final items = state.items;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BonusesCatalogPage(
                        onlyFavorites: widget.onlyFavorites,
                        country: widget.country,
                        city: widget.city,
                      ),
                    ),
                  ),
                  child: const Text('Ver todos'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 132,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, index) => SizedBox(
                  width: 280,
                  child: BonusCard(
                    bonus: items[index],
                    compact: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            BonusDetailPage(bonusId: items[index].id),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class BonusesCatalogPage extends StatelessWidget {
  const BonusesCatalogPage({
    this.onlyFavorites = false,
    this.businessId,
    this.country,
    this.city,
    super.key,
  });

  final bool onlyFavorites;
  final String? businessId;
  final String? country;
  final String? city;

  BonusesEvent get _event => BonusesCatalogStarted(
    BonusFilters(
      onlyFavorites: onlyFavorites,
      businessId: businessId,
      country: country,
      city: city,
      activeOnly: true,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return _BonusesListPage(
      title: onlyFavorites ? 'Bonos de favoritos' : 'Bonos',
      emptyMessage: 'No hay bonos disponibles por ahora.',
      event: _event,
      actions: [
        IconButton(
          icon: const Icon(Icons.card_giftcard_outlined),
          tooltip: 'Mis bonos',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const MyBonusesPage()),
          ),
        ),
      ],
    );
  }
}

class MyBonusesPage extends StatelessWidget {
  const MyBonusesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _BonusesListPage(
      title: 'Mis bonos',
      emptyMessage: 'Aun no tienes bonos reclamados.',
      event: const BonusesMineStarted(),
      actions: [
        IconButton(
          icon: const Icon(Icons.history),
          tooltip: 'Historial',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const BonusHistoryPage()),
          ),
        ),
      ],
    );
  }
}

class BonusHistoryPage extends StatelessWidget {
  const BonusHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _BonusesListPage(
      title: 'Historial de bonos',
      emptyMessage: 'Sin historial de bonos.',
      event: BonusesHistoryStarted(),
    );
  }
}

class _BonusesListPage extends StatelessWidget {
  const _BonusesListPage({
    required this.title,
    required this.emptyMessage,
    required this.event,
    this.actions = const [],
  });

  final String title;
  final String emptyMessage;
  final BonusesEvent event;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BonusesBloc(getIt<BonusesRepository>())..add(event),
      child: _BonusesListView(
        title: title,
        emptyMessage: emptyMessage,
        event: event,
        actions: actions,
      ),
    );
  }
}

class _BonusesListView extends StatelessWidget {
  const _BonusesListView({
    required this.title,
    required this.emptyMessage,
    required this.event,
    required this.actions,
  });

  final String title;
  final String emptyMessage;
  final BonusesEvent event;
  final List<Widget> actions;

  Future<void> _reload(BuildContext context) {
    final bloc = context.read<BonusesBloc>();
    final done = bloc.stream.firstWhere(
      (state) => state.status != BonusesStatus.loading,
    );
    bloc.add(event);
    return done;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BonusesBloc, BonusesState>(
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: Text(title), actions: actions),
        body: RefreshIndicator(
          onRefresh: () => _reload(context),
          child: _body(context, state),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, BonusesState state) {
    final loading =
        state.status == BonusesStatus.initial ||
        state.status == BonusesStatus.loading;
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (state.status == BonusesStatus.failure) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            state.errorMessage ?? 'No pudimos cargar los bonos.',
            textAlign: TextAlign.center,
          ),
          TextButton(
            onPressed: () => _reload(context),
            child: const Text('Reintentar'),
          ),
        ],
      );
    }
    if (state.items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [Text(emptyMessage, textAlign: TextAlign.center)],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: state.items.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => BonusCard(
        bonus: state.items[index],
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BonusDetailPage(bonusId: state.items[index].id),
          ),
        ),
      ),
    );
  }
}
