import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_brand_loader.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../data/booking_repository.dart';
import '../bloc/new_reservation_bloc.dart';
import '../bloc/new_reservation_state.dart';
import '../widgets/business_reservation_sheet.dart';

class NewReservationPage extends StatelessWidget {
  const NewReservationPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NewReservationBloc(
        getIt<BookingRepository>(),
        profile: getIt<ProfileRepository>(),
        location: getIt<LocationService>(),
      )..add(const NewReservationLoad()),
      child: const _NewReservationView(),
    );
  }
}

class _NewReservationView extends StatelessWidget {
  const _NewReservationView();

  Future<void> _reload(BuildContext context) {
    final bloc = context.read<NewReservationBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status == NewReservationStatus.loaded ||
          state.status == NewReservationStatus.empty ||
          state.status == NewReservationStatus.failure,
    );
    bloc.add(const NewReservationLoad());
    return done;
  }

  Future<void> _openReservation(
    BuildContext context,
    ReservableBusinessCatalogItem item,
  ) async {
    final booking = await showBusinessReservationSheet(
      context,
      businessId: item.id,
      businessName: item.name,
      options: item.options,
    );
    if (booking != null && context.mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva reserva')),
      body: BlocBuilder<NewReservationBloc, NewReservationState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () => _reload(context),
            child: switch (state.status) {
              NewReservationStatus.initial ||
              NewReservationStatus.loading => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  CiervoBrandLoader(message: 'Buscando comercios con reservas'),
                ],
              ),
              NewReservationStatus.failure => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Text(
                    state.errorMessage ?? 'Intenta nuevamente.',
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () => _reload(context),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
              NewReservationStatus.empty => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: const [
                  CiervoEmptyState(
                    title: 'Sin comercios reservables',
                    description:
                        'No encontramos negocios con reservas disponibles '
                        'cerca de ti ahora. Intenta más tarde o en otra zona.',
                    icon: Icons.event_busy_outlined,
                  ),
                ],
              ),
              NewReservationStatus.loaded => ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: state.items.length + 1,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Text(
                      'Comercios con reservas disponibles. '
                      'Verás si piden pago anticipado antes de confirmar.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    );
                  }
                  final item = state.items[index - 1];
                  return _ReservableBusinessCard(
                    item: item,
                    onTap: () => _openReservation(context, item),
                  );
                },
              ),
            },
          );
        },
      ),
    );
  }
}

class _ReservableBusinessCard extends StatelessWidget {
  const _ReservableBusinessCard({required this.item, required this.onTap});

  final ReservableBusinessCatalogItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final prepaidCount = item.options
        .where((option) => option.requiresPrepayment)
        .length;
    final freeCount = item.options.length - prepaidCount;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: CiervoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.name, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                [
                  if (item.category.isNotEmpty) item.category,
                  if (item.distanceKm > 0)
                    '${item.distanceKm.toStringAsFixed(1)} km',
                ].join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text('${item.options.length} opciones'),
                  ),
                  if (prepaidCount > 0)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.payments_outlined, size: 16),
                      label: Text(
                        prepaidCount == 1
                            ? 'Con pago anticipado'
                            : '$prepaidCount con anticipo',
                      ),
                    ),
                  if (freeCount > 0)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(
                        Icons.event_available_outlined,
                        size: 16,
                      ),
                      label: Text(
                        freeCount == 1
                            ? 'Sin anticipo'
                            : '$freeCount sin anticipo',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ...item.options
                  .take(3)
                  .map(
                    (option) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• ${option.displayName} — ${option.paymentLabel()}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
              if (item.options.length > 3)
                Text(
                  '+${item.options.length - 3} más',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Reservar',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
