import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/models/ticket_models.dart';
import '../../domain/repositories/tickets_repository.dart';
import '../bloc/tickets_catalog_bloc.dart';
import '../bloc/tickets_catalog_state.dart';

class TicketsCatalogPage extends StatelessWidget {
  const TicketsCatalogPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TicketsCatalogBloc(
        getIt<TicketsRepository>(),
        location: getIt<LocationService>(),
      )..add(const TicketsCatalogLoad()),
      child: const _TicketsCatalogView(),
    );
  }
}

class _TicketsCatalogView extends StatefulWidget {
  const _TicketsCatalogView();

  @override
  State<_TicketsCatalogView> createState() => _TicketsCatalogViewState();
}

class _TicketsCatalogViewState extends State<_TicketsCatalogView> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload(BuildContext context) {
    final bloc = context.read<TicketsCatalogBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status == TicketsCatalogStatus.loaded ||
          state.status == TicketsCatalogStatus.empty ||
          state.status == TicketsCatalogStatus.failure,
    );
    bloc.add(
      TicketsCatalogLoad(
        category: bloc.state.category,
        country: bloc.state.country,
        city: bloc.state.city,
      ),
    );
    return done;
  }

  List<String> _citiesForCountry(String? country, String? city) {
    final known = switch (country) {
      'CO' => const [
        'Bogotá',
        'Medellín',
        'Cali',
        'Barranquilla',
        'Cartagena',
        'Funza',
        'Mosquera',
      ],
      'CL' => const ['Santiago', 'Valparaíso', 'Concepción'],
      'MX' => const ['Ciudad de Mexico', 'Guadalajara', 'Monterrey'],
      'PE' => const ['Lima', 'Arequipa', 'Cusco'],
      'AR' => const ['Buenos Aires', 'Córdoba', 'Rosario'],
      _ => const <String>[],
    };
    if (city != null && !known.contains(city)) return [city, ...known];
    return known;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TicketsCatalogBloc, TicketsCatalogState>(
      builder: (context, state) {
        return Scaffold(
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Nombre, CIERVO ID o @evento',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
          ),
          appBar: AppBar(
            title: const Text('Tickets'),
            actions: [
              IconButton(
                tooltip: 'Mis entradas',
                onPressed: () => context.push('/tickets/wallet'),
                icon: const Icon(Icons.confirmation_number_outlined),
              ),
            ],
          ),
          body: Column(
            children: [
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: const Text('Todos'),
                        selected: state.category == null,
                        onSelected: (_) =>
                            context.read<TicketsCatalogBloc>().add(
                              TicketsCatalogLoad(
                                country: state.country,
                                city: state.city,
                              ),
                            ),
                      ),
                    ),
                    for (final category in TicketEventCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(category.label),
                          selected: state.category == category,
                          onSelected: (_) =>
                              context.read<TicketsCatalogBloc>().add(
                                TicketsCatalogLoad(
                                  category: category,
                                  country: state.country,
                                  city: state.city,
                                ),
                              ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey('country-${state.country}'),
                        initialValue: state.country,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'País',
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Todos los países'),
                          ),
                          for (final code
                              in CountryRegistration.paymentCountryCodes)
                            DropdownMenuItem<String?>(
                              value: code,
                              child: Text(
                                CountryRegistration.countryLabel(code),
                              ),
                            ),
                        ],
                        onChanged: (value) =>
                            context.read<TicketsCatalogBloc>().add(
                              TicketsCatalogLoad(
                                category: state.category,
                                country: value,
                              ),
                            ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey('city-${state.country}-${state.city}'),
                        initialValue: state.city,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Ciudad',
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Todas las ciudades'),
                          ),
                          for (final city in _citiesForCountry(
                            state.country,
                            state.city,
                          ))
                            DropdownMenuItem<String?>(
                              value: city,
                              child: Text(city),
                            ),
                        ],
                        onChanged: (value) =>
                            context.read<TicketsCatalogBloc>().add(
                              TicketsCatalogLoad(
                                category: state.category,
                                country: state.country,
                                city: value,
                              ),
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _CatalogBody(
                  state: state,
                  onReload: _reload,
                  query: _query,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CatalogBody extends StatelessWidget {
  const _CatalogBody({
    required this.state,
    required this.onReload,
    required this.query,
  });

  final TicketsCatalogState state;
  final Future<void> Function(BuildContext context) onReload;
  final String query;

  bool _matches(TicketEventSummary event) {
    final raw = query.trim().toLowerCase();
    if (raw.isEmpty) return true;
    final needle = raw.startsWith('@') ? raw.substring(1) : raw;
    return event.title.toLowerCase().contains(needle) ||
        event.id.toLowerCase().contains(needle) ||
        (event.city ?? '').toLowerCase().contains(needle) ||
        (event.venue ?? '').toLowerCase().contains(needle);
  }

  @override
  Widget build(BuildContext context) {
    return switch (state.status) {
      TicketsCatalogStatus.initial ||
      TicketsCatalogStatus.loading => const CiervoLoadingState(itemCount: 5),
      TicketsCatalogStatus.failure => CiervoErrorState(
        title: 'No pudimos cargar eventos',
        description: state.errorMessage ?? 'Intenta nuevamente.',
        onRetry: () => onReload(context),
      ),
      TicketsCatalogStatus.empty => CiervoEmptyState(
        title: 'Sin eventos por ahora',
        description:
            'Prueba otra categoría o vuelve más tarde. Disponible en día, noche y 24h.',
        icon: Icons.confirmation_number_outlined,
        actionLabel: 'Reintentar',
        onAction: () => onReload(context),
      ),
      TicketsCatalogStatus.loaded => () {
        final nearby = state.nearby.where(_matches).toList();
        final highlights = state.highlights.where(_matches).toList();
        final recommended = state.recommended.where(_matches).toList();
        final events = state.events.where(_matches).toList();
        if (nearby.isEmpty &&
            highlights.isEmpty &&
            recommended.isEmpty &&
            events.isEmpty) {
          return const CiervoEmptyState(
            title: 'Sin coincidencias',
            description: 'Prueba con el nombre, el CIERVO ID o @evento.',
            icon: Icons.search_off,
          );
        }
        return RefreshIndicator(
          onRefresh: () => onReload(context),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              if (nearby.isNotEmpty) ...[
                Text(
                  'Cerca de ti',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                ...nearby.map((event) => _EventCard(event: event)),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (highlights.isNotEmpty) ...[
                Text(
                  'Destacados',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 200,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: highlights.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, index) => SizedBox(
                      width: 240,
                      height: 200,
                      child: _EventCard(event: highlights[index], compact: true),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (recommended.isNotEmpty) ...[
                Text('Para ti', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                ...recommended.map((event) => _EventCard(event: event)),
                const SizedBox(height: AppSpacing.lg),
              ],
              Text(
                state.category == null
                    ? 'Todos los eventos'
                    : state.category!.label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              ...events.map((event) => _EventCard(event: event)),
            ],
          ),
        );
      }(),
    };
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, this.compact = false});

  final TicketEventSummary event;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final price = event.minPrice == null
        ? null
        : DisplayFormatters.formatMoney(
            event.minPrice!,
            currency: event.currency ?? 'COP',
          );
    final subtitle = [
      event.category.label,
      if (event.city?.isNotEmpty == true) event.city,
      if (event.venue?.isNotEmpty == true) event.venue,
      if (event.distanceKm != null)
        '${event.distanceKm!.toStringAsFixed(event.distanceKm! < 10 ? 1 : 0)} km',
    ].join(' · ');

    return SizedBox(
      height: compact ? double.infinity : null,
      child: Card(
        margin: EdgeInsets.only(bottom: compact ? 0 : AppSpacing.sm),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () =>
              context.push('/tickets/${Uri.encodeComponent(event.id)}'),
          child: Padding(
            padding: EdgeInsets.all(compact ? AppSpacing.sm : AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          event.category.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                    if (price != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        'desde $price',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.labelLarge?.copyWith(color: scheme.primary),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: compact ? 6 : AppSpacing.sm),
                Text(
                  event.title,
                  maxLines: compact ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: compact ? 15 : null,
                    height: 1.2,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: compact ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (event.startsAt != null) ...[
                  if (compact) const Spacer() else const SizedBox(height: 4),
                  Text(
                    DisplayFormatters.formatDate(
                      event.startsAt!,
                      includeTime: true,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
