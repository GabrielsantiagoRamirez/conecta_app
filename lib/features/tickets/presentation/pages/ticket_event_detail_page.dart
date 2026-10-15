// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/models/ticket_models.dart';
import '../../domain/repositories/tickets_repository.dart';
import '../bloc/tickets_detail_bloc.dart';
import '../bloc/tickets_detail_state.dart';

class TicketEventDetailPage extends StatelessWidget {
  const TicketEventDetailPage({required this.eventId, super.key});

  final String eventId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          TicketsDetailBloc(getIt<TicketsRepository>())
            ..add(TicketsDetailLoad(eventId)),
      child: _TicketEventDetailView(eventId: eventId),
    );
  }
}

class _TicketEventDetailView extends StatefulWidget {
  const _TicketEventDetailView({required this.eventId});

  final String eventId;

  @override
  State<_TicketEventDetailView> createState() => _TicketEventDetailViewState();
}

class _TicketEventDetailViewState extends State<_TicketEventDetailView> {
  TicketType? _selectedType;
  int _quantity = 1;

  Future<void> _openNext(TicketsDetailState state) async {
    final detail = state.detail;
    if (detail == null || !mounted) return;
    final encodedId = Uri.encodeComponent(detail.id);
    final query = <String, String>{
      'qty': '$_quantity',
      if (_selectedType != null) 'typeId': _selectedType!.id,
    };
    final path = state.next == TicketsDetailNext.seats
        ? '/tickets/$encodedId/seats'
        : '/tickets/$encodedId/checkout';
    await context.push(Uri(path: path, queryParameters: query).toString());
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocListener<TicketsDetailBloc, TicketsDetailState>(
      listenWhen: (previous, current) =>
          current.nextToken != previous.nextToken ||
          current.detail != previous.detail,
      listener: (context, state) {
        if (state.detail != null &&
            _selectedType == null &&
            state.detail!.ticketTypes.isNotEmpty) {
          setState(() => _selectedType = state.detail!.ticketTypes.first);
        }
        if (state.next != TicketsDetailNext.none &&
            state.status != TicketsDetailStatus.submitting) {
          _openNext(state);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Evento')),
        body: BlocBuilder<TicketsDetailBloc, TicketsDetailState>(
          builder: (context, state) {
            if (state.status == TicketsDetailStatus.initial ||
                state.status == TicketsDetailStatus.loading ||
                state.detail == null &&
                    state.status != TicketsDetailStatus.failure) {
              return const CiervoLoadingState(itemCount: 4);
            }
            if (state.status == TicketsDetailStatus.failure ||
                state.detail == null) {
              return CiervoErrorState(
                title: 'No pudimos cargar el evento',
                description: state.errorMessage ?? 'Intenta nuevamente.',
                onRetry: () => context.read<TicketsDetailBloc>().add(
                  TicketsDetailLoad(widget.eventId),
                ),
              );
            }
            final detail = state.detail!;
            final checking = state.status == TicketsDetailStatus.submitting;
            final price = _selectedType?.price ?? detail.minPrice;
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Text(
                  detail.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  [
                    detail.category.label,
                    if (detail.city != null) detail.city!,
                    if (detail.venue != null) detail.venue!,
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (detail.startsAt != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    DisplayFormatters.formatDate(
                      detail.startsAt!,
                      includeTime: true,
                    ),
                  ),
                ],
                if (detail.description?.isNotEmpty == true) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(detail.description!),
                ],
                if (detail.ticketTypes.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Tipo de entrada',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...detail.ticketTypes.map(
                    (type) => RadioListTile<String>(
                      value: type.id,
                      groupValue: _selectedType?.id,
                      title: Text(type.name),
                      subtitle: Text(
                        DisplayFormatters.formatMoney(
                          type.price,
                          currency: type.currency,
                        ),
                      ),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _selectedType = detail.ticketTypes.firstWhere(
                            (item) => item.id == value,
                          );
                        });
                      },
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Cantidad',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: _quantity <= 1
                          ? null
                          : () => setState(() => _quantity--),
                      icon: const Icon(Icons.remove),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        '$_quantity',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: _quantity >= 10
                          ? null
                          : () => setState(() => _quantity++),
                      icon: const Icon(Icons.add),
                    ),
                    const Spacer(),
                    if (price != null)
                      Text(
                        DisplayFormatters.formatMoney(
                          price * _quantity,
                          currency: detail.currency,
                        ),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                CiervoButton(
                  label: checking ? 'Preparando…' : 'Continuar',
                  icon: Icons.confirmation_number_outlined,
                  onPressed: checking
                      ? null
                      : () => context.read<TicketsDetailBloc>().add(
                          TicketsDetailCheckSeats(
                            detail.id,
                            hasSeatingPlan: detail.hasSeatingPlan,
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
