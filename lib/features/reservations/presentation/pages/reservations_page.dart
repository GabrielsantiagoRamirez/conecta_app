// ignore_for_file: unnecessary_underscores

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_brand_loader.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../core/utils/display_labels.dart';
import '../../data/booking_repository.dart';
import '../../../users/domain/entities/user_search_result.dart';
import '../../../users/presentation/pages/user_search_page.dart';
import '../../../wallet/presentation/pages/request_money_page.dart';
import '../../domain/entities/booking.dart';
import '../../../qr_wallet/domain/entities/ciervo_qr_item.dart';
import '../../../qr_wallet/presentation/widgets/ciervo_qr_card.dart';
import '../bloc/reservations_bloc.dart';
import '../bloc/reservations_state.dart';
import 'new_reservation_page.dart';

class ReservationsPage extends StatelessWidget {
  const ReservationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ReservationsBloc(getIt<BookingRepository>())
            ..add(const ReservationsLoad()),
      child: const _ReservationsView(),
    );
  }
}

class _ReservationsView extends StatefulWidget {
  const _ReservationsView();

  @override
  State<_ReservationsView> createState() => _ReservationsViewState();
}

class _ReservationsViewState extends State<_ReservationsView> {
  String _city = '';
  String _zone = '';

  Future<void> _reload(BuildContext context) {
    final bloc = context.read<ReservationsBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status == ReservationsStatus.loaded ||
          state.status == ReservationsStatus.empty ||
          state.status == ReservationsStatus.failure,
    );
    bloc.add(const ReservationsLoad());
    return done;
  }

  Future<void> _openNewReservation(BuildContext context) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const NewReservationPage()),
    );
    if (created == true && context.mounted) {
      context.read<ReservationsBloc>().add(const ReservationsLoad());
    }
  }

  Future<void> _searchByCode(BuildContext context) async {
    final identity = TextEditingController();
    final city = TextEditingController(text: _city);
    final zone = TextEditingController(text: _zone);
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buscar reserva'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Filtra por CIERVO ID, @usuario o código RSV. '
              'También puedes acotar por ciudad y zona.',
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: identity,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'CIERVO ID, @usuario o código',
                hintText: 'CIERVO-12345678 · @toesca · RSV-AB12CD34',
              ),
            ),
            TextField(
              controller: city,
              decoration: const InputDecoration(labelText: 'Ciudad'),
            ),
            TextField(
              controller: zone,
              decoration: const InputDecoration(labelText: 'Zona'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buscar'),
          ),
        ],
      ),
    );
    final code = identity.text.trim();
    final nextCity = city.text.trim();
    final nextZone = zone.text.trim();
    identity.dispose();
    city.dispose();
    zone.dispose();
    if (accepted != true || !context.mounted) return;
    setState(() {
      _city = nextCity;
      _zone = nextZone;
    });
    if (code.isEmpty) return;
    context.read<ReservationsBloc>().add(ReservationsLookup(code));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ReservationsBloc, ReservationsState>(
      listenWhen: (previous, current) =>
          current.noticeToken != previous.noticeToken,
      listener: (context, state) {
        switch (state.notice) {
          case ReservationsNotice.lookupFound:
            final booking = state.lookupBooking;
            if (booking == null) return;
            showDialog<void>(
              context: context,
              builder: (_) => AlertDialog(
                title: Text(booking.publicCode),
                content: _BookingDetails(booking: booking),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cerrar'),
                  ),
                ],
              ),
            );
          case ReservationsNotice.lookupFailed:
          case ReservationsNotice.failed:
          case ReservationsNotice.invited:
          case ReservationsNotice.accepted:
          case ReservationsNotice.rejected:
            final message = state.noticeMessage;
            if (message == null) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(message)));
          case ReservationsNotice.none:
            break;
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mis reservas'),
          actions: [
            IconButton(
              tooltip: 'Buscar por codigo',
              onPressed: () => _searchByCode(context),
              icon: const Icon(Icons.manage_search),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openNewReservation(context),
          icon: const Icon(Icons.add),
          label: const Text('Nueva reserva'),
        ),
        body: BlocBuilder<ReservationsBloc, ReservationsState>(
          builder: (context, state) {
            if (state.status == ReservationsStatus.initial ||
                (state.status == ReservationsStatus.loading &&
                    state.bookings.isEmpty)) {
              return const CiervoBrandLoader(message: 'Cargando tus reservas');
            }
            if (state.status == ReservationsStatus.failure) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(state.errorMessage ?? 'Intenta nuevamente.'),
                      TextButton(
                        onPressed: () => _reload(context),
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (state.status == ReservationsStatus.empty ||
                state.bookings.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: CiervoEmptyState(
                  title: 'Aun no tienes reservas',
                  description: 'Tus proximas reservas apareceran aqui.',
                  icon: Icons.event_available_outlined,
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: () => _reload(context),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: _groupedBookings(
                  state.bookings.where((booking) {
                    final city = _city.toLowerCase();
                    final zone = _zone.toLowerCase();
                    final cityOk =
                        city.isEmpty ||
                        (booking.city ?? '').toLowerCase().contains(city);
                    final zoneText =
                        '${booking.categoryName ?? ''} ${booking.businessName ?? ''}'
                            .toLowerCase();
                    final zoneOk = zone.isEmpty || zoneText.contains(zone);
                    return cityOk && zoneOk;
                  }).toList(),
                )
                    .expand(
                      (group) => [
                        Padding(
                          padding: const EdgeInsets.only(
                            top: AppSpacing.sm,
                            bottom: AppSpacing.xs,
                          ),
                          child: Text(
                            group.key,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        ...group.value.map(
                          (booking) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: _BookingCard(
                              booking: booking,
                              busy:
                                  state.busyBookingId == booking.id &&
                                  state.status == ReservationsStatus.submitting,
                              onRefresh: () => context
                                  .read<ReservationsBloc>()
                                  .add(const ReservationsLoad()),
                            ),
                          ),
                        ),
                      ],
                    )
                    .toList(),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.booking,
    required this.onRefresh,
    required this.busy,
  });

  final Booking booking;
  final VoidCallback onRefresh;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: _BookingDetails(
        booking: booking,
        onRefresh: onRefresh,
        busy: busy,
      ),
    ),
  );
}

class _BookingDetails extends StatelessWidget {
  const _BookingDetails({
    required this.booking,
    this.onRefresh,
    this.busy = false,
  });

  final Booking booking;
  final VoidCallback? onRefresh;
  final bool busy;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(booking.publicCode, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.xs),
      _line('Estado', DisplayLabels.bookingStatus(booking.status)),
      _line('Fecha', _date(booking.bookingDate)),
      _line('Negocio', booking.businessName ?? 'Sin información'),
      if ((booking.city ?? '').isNotEmpty) _line('Ciudad', booking.city!),
      if ((booking.categoryName ?? '').isNotEmpty)
        _line('Categoría', booking.categoryName!),
      if ((booking.time ?? '').isNotEmpty) _line('Hora', booking.time!),
      _line('Tipo', booking.bookingType),
      _line('Personas', '${booking.peopleCount}'),
      _line(
        'Total',
        booking.totalAmount == null ? 'Por definir' : '${booking.totalAmount}',
      ),
      _line('Moneda', booking.currency),
      if (booking.totalAmount != null && booking.totalAmount! > 0) ...[
        const SizedBox(height: AppSpacing.sm),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RequestMoneyPage(
                bookingId: booking.id,
                businessId: booking.businessId,
                initialAmount: booking.totalAmount?.toDouble(),
                initialCurrency: booking.currency,
              ),
            ),
          ),
          icon: const Icon(Icons.chat_outlined),
          label: const Text('Pedir pago con Pindunk'),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      _BookingGuestsPanel(booking: booking, busy: busy),
      if (booking.requiresPrepayment &&
          !_isBookingConfirmed(booking.status)) ...[
        Text(
          'Anticipo pendiente',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      CiervoQrCard(
        onRefresh: onRefresh,
        item: CiervoQrItem(
          id: '${booking.id}',
          type: CiervoQrType.booking,
          status: _qrStatusForBooking(booking),
          reference: booking.publicCode,
          title: _isBookingConfirmed(booking.status)
              ? 'Presenta este codigo/QR en el negocio'
              : 'QR disponible cuando la reserva esté confirmada',
          subtitle: booking.businessName,
          qrId: booking.qrId,
          qrPayload: booking.qrPayload,
          expiresAt: booking.qrExpiresAt,
          eventDate: booking.bookingDate,
          rawStatus: booking.status,
        ),
      ),
    ],
  );

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Text('$label: $value'),
  );

  String _date(DateTime? value) => value == null
      ? 'Sin información'
      : value.toLocal().toString().substring(0, 16);
}

bool _isBookingConfirmed(String status) {
  final text = status.trim().toLowerCase();
  return text.contains('confirm') ||
      text.contains('approved') ||
      text.contains('paid') ||
      text.contains('acept');
}

CiervoQrStatus _qrStatusForBooking(Booking booking) {
  final text = booking.status.trim().toLowerCase();
  if (text.contains('cancel') ||
      text.contains('reject') ||
      text.contains('denied')) {
    return CiervoQrStatus.cancelled;
  }
  if (text.contains('expir')) return CiervoQrStatus.expired;
  if (booking.requiresPrepayment && !_isBookingConfirmed(text)) {
    return CiervoQrStatus.unknown;
  }
  if (_isBookingConfirmed(text)) return CiervoQrStatus.active;
  if (text.contains('pending') || text.contains('pendiente')) {
    return CiervoQrStatus.unknown;
  }
  return CiervoQrStatus.unknown;
}

List<MapEntry<String, List<Booking>>> _groupedBookings(List<Booking> bookings) {
  final sorted = [...bookings]
    ..sort((a, b) {
      final ad = a.bookingDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bd = b.bookingDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bd.compareTo(ad);
    });
  final groups = <String, List<Booking>>{};
  for (final booking in sorted) {
    final date = booking.bookingDate;
    final key = date == null
        ? 'Sin fecha'
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    groups.putIfAbsent(key, () => []).add(booking);
  }
  return groups.entries.toList();
}

class _BookingGuestsPanel extends StatelessWidget {
  const _BookingGuestsPanel({required this.booking, required this.busy});

  final Booking booking;
  final bool busy;

  Future<void> _invite(BuildContext context) async {
    final picked = await Navigator.of(context).push<UserSearchResult>(
      MaterialPageRoute(
        builder: (_) => const UserSearchPage(pickRecipient: true),
      ),
    );
    if (picked == null || !context.mounted) return;
    final userId = int.tryParse(picked.userId);
    context.read<ReservationsBloc>().add(
      ReservationsInviteGuests(
        bookingId: booking.id,
        userIds: userId == null ? const [] : [userId],
        ciervoUserCodes: [
          if (picked.ciervoUserCode != null &&
              picked.ciervoUserCode!.isNotEmpty)
            picked.ciervoUserCode!,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingGuest =
        !booking.isHost &&
        (booking.guestStatus ?? '').toLowerCase().contains('pend');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Invitados', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        if (booking.guests.isEmpty)
          const Text('Todavía no hay invitados Ciervo.')
        else
          ...booking.guests.map(
            (guest) => Text(
              '${guest.displayName}${guest.status == null ? '' : ' · ${guest.status}'}',
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        if (booking.isHost)
          OutlinedButton.icon(
            onPressed: busy ? null : () => _invite(context),
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('Invitar contacto'),
          ),
        if (pendingGuest)
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: busy
                      ? null
                      : () => context.read<ReservationsBloc>().add(
                          ReservationsRespondGuest(
                            bookingId: booking.id,
                            accept: true,
                          ),
                        ),
                  child: const Text('Aceptar'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => context.read<ReservationsBloc>().add(
                          ReservationsRespondGuest(
                            bookingId: booking.id,
                            accept: false,
                          ),
                        ),
                  child: const Text('Rechazar'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
