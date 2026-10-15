import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/tickets_repository.dart';
import '../bloc/tickets_seats_bloc.dart';
import '../bloc/tickets_seats_state.dart';

class TicketSeatsPage extends StatelessWidget {
  const TicketSeatsPage({
    required this.eventId,
    required this.quantity,
    this.ticketTypeId,
    super.key,
  });

  final String eventId;
  final int quantity;
  final String? ticketTypeId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          TicketsSeatsBloc(getIt<TicketsRepository>())
            ..add(TicketsSeatsLoad(eventId)),
      child: _TicketSeatsView(
        eventId: eventId,
        quantity: quantity,
        ticketTypeId: ticketTypeId,
      ),
    );
  }
}

class _TicketSeatsView extends StatefulWidget {
  const _TicketSeatsView({
    required this.eventId,
    required this.quantity,
    this.ticketTypeId,
  });

  final String eventId;
  final int quantity;
  final String? ticketTypeId;

  @override
  State<_TicketSeatsView> createState() => _TicketSeatsViewState();
}

class _TicketSeatsViewState extends State<_TicketSeatsView> {
  final Set<String> _selected = {};
  String? _localError;
  TicketsSeatsBloc? _bloc;
  var _checkoutOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bloc = context.read<TicketsSeatsBloc>();
  }

  @override
  void dispose() {
    final holdId = _bloc?.state.holdId;
    if (!_checkoutOpen && holdId != null && holdId.isNotEmpty) {
      _bloc!.add(TicketsSeatsRelease(eventId: widget.eventId, holdId: holdId));
    }
    super.dispose();
  }

  Future<void> _openCheckout(String? holdId) async {
    _checkoutOpen = true;
    final encodedId = Uri.encodeComponent(widget.eventId);
    await context.push(
      Uri(
        path: '/tickets/$encodedId/checkout',
        queryParameters: {
          'qty': '${widget.quantity}',
          if (widget.ticketTypeId != null) 'typeId': widget.ticketTypeId!,
          if (holdId != null && holdId.isNotEmpty) 'holdId': holdId,
          if (_selected.isNotEmpty) 'seats': _selected.join(','),
        },
      ).toString(),
    );
    _checkoutOpen = false;
    if (!mounted || holdId == null || holdId.isEmpty) return;
    context.read<TicketsSeatsBloc>().add(
      TicketsSeatsRelease(eventId: widget.eventId, holdId: holdId),
    );
  }

  void _reserve() {
    if (_selected.length != widget.quantity) {
      setState(
        () => _localError =
            'Selecciona exactamente ${widget.quantity} asiento(s).',
      );
      return;
    }
    setState(() => _localError = null);
    context.read<TicketsSeatsBloc>().add(
      TicketsSeatsReserve(eventId: widget.eventId, seatIds: _selected.toList()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocListener<TicketsSeatsBloc, TicketsSeatsState>(
      listenWhen: (previous, current) =>
          current.reserveToken != previous.reserveToken,
      listener: (context, state) {
        final holdId = state.holdId;
        if (holdId == null) return;
        _openCheckout(holdId);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Elegir asientos')),
        body: BlocBuilder<TicketsSeatsBloc, TicketsSeatsState>(
          builder: (context, state) {
            if (state.status == TicketsSeatsStatus.initial ||
                state.status == TicketsSeatsStatus.loading) {
              return const CiervoLoadingState(itemCount: 4);
            }
            if (state.status == TicketsSeatsStatus.failure) {
              return CiervoErrorState(
                title: 'No pudimos cargar asientos',
                description: state.errorMessage ?? 'Intenta nuevamente.',
                onRetry: () => context.read<TicketsSeatsBloc>().add(
                  TicketsSeatsLoad(widget.eventId),
                ),
              );
            }
            if (state.status == TicketsSeatsStatus.empty ||
                state.seats.isEmpty) {
              return CiervoEmptyState(
                title: 'Sin plano de asientos',
                description:
                    'Este evento no tiene asientos numerados. Continúa al pago.',
                icon: Icons.event_seat_outlined,
                actionLabel: 'Ir al checkout',
                onAction: () => _openCheckout(null),
              );
            }
            final busy = state.status == TicketsSeatsStatus.submitting;
            final error = _localError ?? state.errorMessage;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'Selecciona ${widget.quantity} asiento(s). '
                    'Elegidos: ${_selected.length}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 6,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                    itemCount: state.seats.length,
                    itemBuilder: (context, index) {
                      final seat = state.seats[index];
                      final selected = _selected.contains(seat.id);
                      final enabled = seat.available || selected;
                      return InkWell(
                        onTap: !enabled || busy
                            ? null
                            : () {
                                setState(() {
                                  if (selected) {
                                    _selected.remove(seat.id);
                                  } else if (_selected.length <
                                      widget.quantity) {
                                    _selected.add(seat.id);
                                  }
                                  _localError = null;
                                });
                              },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: !seat.available
                                ? scheme.surfaceContainerHighest
                                : selected
                                ? scheme.primary
                                : scheme.surfaceContainerHigh,
                            border: Border.all(
                              color: selected
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                            ),
                          ),
                          child: Text(
                            seat.label,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: selected
                                      ? scheme.onPrimary
                                      : seat.available
                                      ? scheme.onSurface
                                      : scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: Text(error, style: TextStyle(color: scheme.error)),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: CiervoButton(
                    label: busy ? 'Reservando…' : 'Continuar',
                    onPressed: busy ? null : _reserve,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
