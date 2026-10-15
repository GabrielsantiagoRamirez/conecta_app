import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_brand_loader.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import '../../domain/entities/booking.dart';
import '../bloc/reservation_prepayment_bloc.dart';
import '../bloc/reservation_prepayment_state.dart';

class ReservationPrepaymentPage extends StatelessWidget {
  const ReservationPrepaymentPage({
    required this.booking,
    required this.businessId,
    super.key,
  });

  final Booking booking;
  final String businessId;

  @override
  Widget build(BuildContext context) {
    final resolvedBusinessId =
        '${booking.businessId ?? int.tryParse(businessId) ?? businessId}';
    return BlocProvider(
      create: (_) =>
          ReservationPrepaymentBloc(getIt<PaymentsRepository>())..add(
            ReservationPrepaymentCreate(
              bookingId: '${booking.id}',
              businessId: resolvedBusinessId,
            ),
          ),
      child: _ReservationPrepaymentView(
        booking: booking,
        businessId: resolvedBusinessId,
      ),
    );
  }
}

class _ReservationPrepaymentView extends StatefulWidget {
  const _ReservationPrepaymentView({
    required this.booking,
    required this.businessId,
  });

  final Booking booking;
  final String businessId;

  @override
  State<_ReservationPrepaymentView> createState() =>
      _ReservationPrepaymentViewState();
}

class _ReservationPrepaymentViewState extends State<_ReservationPrepaymentView>
    with WidgetsBindingObserver {
  var _checkoutOpened = false;
  String? _launchError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _checkoutOpened) {
      final bloc = context.read<ReservationPrepaymentBloc>();
      if (!bloc.state.busy && bloc.state.intent != null) {
        bloc.add(const ReservationPrepaymentCheck());
      }
    }
  }

  Future<void> _openCheckout(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _launchError =
            'Aún no hay enlace de pago. Usa “Reintentar preparar pago” '
            'si el anticipo no se preparó.';
      });
      return;
    }
    final opened = await launchUrl(
      Uri.parse(trimmed),
      mode: LaunchMode.externalApplication,
    );
    if (!mounted) return;
    setState(() {
      _checkoutOpened = opened;
      _launchError = opened
          ? null
          : 'No pudimos abrir el enlace de pago. Intenta nuevamente.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ReservationPrepaymentBloc, ReservationPrepaymentState>(
      listenWhen: (previous, current) =>
          current.openCheckoutToken != previous.openCheckoutToken ||
          current.approvedToken != previous.approvedToken,
      listener: (context, state) {
        if (state.approvedToken != 0 &&
            state.status != ReservationPrepaymentStatus.submitting) {
          final approved = state.intent?.isApproved ?? false;
          if (approved) {
            Navigator.of(context).pop(true);
            return;
          }
        }
        if (state.openCheckoutToken > 0) {
          _openCheckout(state.intent?.checkoutUrl ?? '');
        }
      },
      child: BlocBuilder<ReservationPrepaymentBloc, ReservationPrepaymentState>(
        builder: (context, state) {
          final num amount =
              state.intent?.amount ??
              widget.booking.prepaymentAmount ??
              widget.booking.totalAmount ??
              0;
          final currency =
              ((state.intent?.currency ?? widget.booking.currency)
                  .trim()
                  .isEmpty)
              ? widget.booking.currency
              : (state.intent?.currency ?? widget.booking.currency);
          final busy = state.busy;
          final hasCheckout = (state.intent?.checkoutUrl ?? '')
              .trim()
              .isNotEmpty;
          final error = _launchError ?? state.errorMessage;

          return Scaffold(
            appBar: AppBar(title: const Text('Pagar anticipo')),
            body: Stack(
              children: [
                ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    Icon(
                      Icons.event_available_outlined,
                      size: 56,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      widget.booking.businessName ?? 'Reserva',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Anticipo: $currency ${amount.toStringAsFixed(0)}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Se abrirá el checkout del proveedor configurado por el '
                      'servidor para el país y moneda de este negocio.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (error != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        error,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    if (!hasCheckout)
                      CiervoButton(
                        label: 'Reintentar preparar pago',
                        icon: Icons.refresh,
                        onPressed: busy
                            ? null
                            : () =>
                                  context.read<ReservationPrepaymentBloc>().add(
                                    ReservationPrepaymentCreate(
                                      bookingId: '${widget.booking.id}',
                                      businessId: widget.businessId,
                                    ),
                                  ),
                      )
                    else ...[
                      CiervoButton(
                        label: 'Abrir enlace de pago',
                        icon: Icons.open_in_new,
                        onPressed: busy
                            ? null
                            : () => _openCheckout(
                                state.intent?.checkoutUrl ?? '',
                              ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      CiervoButton(
                        label: 'Ya pagué, consultar estado',
                        icon: Icons.refresh,
                        variant: CiervoButtonVariant.secondary,
                        onPressed: busy
                            ? null
                            : () => context
                                  .read<ReservationPrepaymentBloc>()
                                  .add(const ReservationPrepaymentCheck()),
                      ),
                    ],
                  ],
                ),
                if (busy)
                  const Positioned.fill(
                    child: ColoredBox(
                      color: Color(0xE6070708),
                      child: CiervoBrandLoader(
                        message: 'Preparando pago seguro',
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
