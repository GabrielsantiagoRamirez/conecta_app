// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/models/ticket_models.dart';
import '../../domain/repositories/tickets_repository.dart';
import '../bloc/tickets_checkout_bloc.dart';
import '../bloc/tickets_checkout_state.dart';

class TicketCheckoutPage extends StatelessWidget {
  const TicketCheckoutPage({
    required this.eventId,
    required this.quantity,
    this.ticketTypeId,
    this.holdId,
    this.seatIds = const [],
    super.key,
  });

  final String eventId;
  final int quantity;
  final String? ticketTypeId;
  final String? holdId;
  final List<String> seatIds;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          TicketsCheckoutBloc(getIt<TicketsRepository>())
            ..add(TicketsCheckoutLoad(eventId)),
      child: _TicketCheckoutView(
        eventId: eventId,
        quantity: quantity,
        ticketTypeId: ticketTypeId,
        holdId: holdId,
        seatIds: seatIds,
      ),
    );
  }
}

class _TicketCheckoutView extends StatefulWidget {
  const _TicketCheckoutView({
    required this.eventId,
    required this.quantity,
    this.ticketTypeId,
    this.holdId,
    this.seatIds = const [],
  });

  final String eventId;
  final int quantity;
  final String? ticketTypeId;
  final String? holdId;
  final List<String> seatIds;

  @override
  State<_TicketCheckoutView> createState() => _TicketCheckoutViewState();
}

class _TicketCheckoutViewState extends State<_TicketCheckoutView> {
  TicketPaymentMethod _method = TicketPaymentMethod.ciervoBalance;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocListener<TicketsCheckoutBloc, TicketsCheckoutState>(
      listenWhen: (previous, current) =>
          current.payToken != previous.payToken && current.paidTicketId != null,
      listener: (context, state) {
        final ticketId = state.paidTicketId;
        if (ticketId == null) return;
        context.go('/tickets/wallet/${Uri.encodeComponent(ticketId)}');
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Pagar entradas')),
        body: BlocBuilder<TicketsCheckoutBloc, TicketsCheckoutState>(
          builder: (context, state) {
            if (state.status == TicketsCheckoutStatus.initial ||
                state.status == TicketsCheckoutStatus.loading ||
                (state.detail == null &&
                    state.status != TicketsCheckoutStatus.failure)) {
              return const CiervoLoadingState(itemCount: 3);
            }
            if (state.status == TicketsCheckoutStatus.failure ||
                state.detail == null) {
              return CiervoErrorState(
                title: 'No pudimos preparar el pago',
                description: state.errorMessage ?? 'Intenta nuevamente.',
                onRetry: () => context.read<TicketsCheckoutBloc>().add(
                  TicketsCheckoutLoad(widget.eventId),
                ),
              );
            }
            final detail = state.detail!;
            final busy = state.status == TicketsCheckoutStatus.submitting;
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Text(
                  detail.title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text('Cantidad: ${widget.quantity}'),
                if (widget.seatIds.isNotEmpty)
                  Text('Asientos: ${widget.seatIds.join(', ')}'),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Método de pago',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                ...TicketPaymentMethod.values.map(
                  (method) => RadioListTile<TicketPaymentMethod>(
                    value: method,
                    groupValue: _method,
                    title: Text(method.label),
                    subtitle: method == TicketPaymentMethod.points
                        ? const Text('Solo si tienes puntos suficientes')
                        : null,
                    onChanged: busy
                        ? null
                        : (value) {
                            if (value != null) setState(() => _method = value);
                          },
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Tarjeta o transferencia bancaria no están disponibles en Tickets.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (state.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    state.errorMessage!,
                    style: TextStyle(color: scheme.error),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                CiervoButton(
                  label: busy ? 'Procesando…' : 'Pagar',
                  icon: Icons.lock_outline,
                  onPressed: busy
                      ? null
                      : () => context.read<TicketsCheckoutBloc>().add(
                          TicketsCheckoutPay(
                            eventId: detail.id,
                            quantity: widget.quantity,
                            paymentMethod: _method,
                            ticketTypeId: widget.ticketTypeId,
                            holdId: widget.holdId,
                            seatIds: widget.seatIds,
                          ),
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
