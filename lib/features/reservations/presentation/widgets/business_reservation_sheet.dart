import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/ciervo_date_picker.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/insufficient_balance_dialog.dart';
import '../../../place_detail/data/business_detail_repository.dart';
import '../../../receipts/domain/entities/action_confirmation.dart';
import '../../../receipts/presentation/pages/action_confirmation_page.dart';
import '../../data/booking_repository.dart';
import '../../domain/entities/booking.dart';
import '../bloc/reservation_create_bloc.dart';
import '../bloc/reservation_create_state.dart';
import '../pages/reservation_prepayment_page.dart';

Future<Booking?> showBusinessReservationSheet(
  BuildContext context, {
  required String businessId,
  required List<ReservableOption> options,
  String? businessName,
  bool showConfirmationReceipt = true,
}) async {
  if (options.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Este negocio aún no tiene opciones de reserva.'),
      ),
    );
    return null;
  }

  final bloc = ReservationCreateBloc(getIt<BookingRepository>());
  try {
    final booking = await showModalBottomSheet<Booking>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => BlocProvider.value(
        value: bloc,
        child: SafeArea(
          child: BusinessReservationSheet(
            businessId: businessId,
            businessName: businessName,
            options: options,
          ),
        ),
      ),
    );
    if (booking == null || !context.mounted) return booking;

    var confirmed = booking;
    var paymentApproved = !booking.requiresPrepayment;
    if (booking.requiresPrepayment) {
      paymentApproved =
          await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(
              builder: (_) => ReservationPrepaymentPage(
                booking: booking,
                businessId: businessId,
              ),
            ),
          ) ==
          true;
    }

    if (booking.requiresPrepayment && paymentApproved && context.mounted) {
      final refreshed = bloc.stream
          .firstWhere((state) => state.refreshToken > 0)
          .timeout(const Duration(seconds: 5), onTimeout: () => bloc.state);
      bloc.add(ReservationRefreshByCode(booking.publicCode));
      final next = await refreshed;
      confirmed = next.booking ?? booking;
    }

    if (showConfirmationReceipt && paymentApproved && context.mounted) {
      await _showBookingReceipt(
        context,
        booking: confirmed,
        fallbackBusinessName: businessName,
      );
    }
    return confirmed;
  } finally {
    await bloc.close();
  }
}

Future<void> _showBookingReceipt(
  BuildContext context, {
  required Booking booking,
  String? fallbackBusinessName,
}) async {
  final base = booking.confirmation;
  final isPending = booking.status.toLowerCase() == 'pending';
  final userCode = base?.userCiervoCode ?? await resolveCurrentCiervoUserCode();
  if (!context.mounted) return;
  await showCiervoPaymentReceipt(
    context,
    confirmation: ActionConfirmation(
      title: booking.requiresPrepayment
          ? 'Reserva y anticipo confirmados'
          : base?.title ??
                (isPending ? 'Reserva solicitada' : 'Reserva confirmada'),
      confirmationCode: base?.confirmationCode ?? booking.publicCode,
      userCiervoCode: userCode,
      businessName:
          base?.businessName ?? booking.businessName ?? fallbackBusinessName,
      amount: booking.requiresPrepayment
          ? booking.prepaymentAmount ?? booking.totalAmount
          : base?.amount ?? booking.totalAmount,
      currency: base?.currency ?? booking.currency,
      status: booking.requiresPrepayment
          ? 'Anticipo pagado'
          : base?.status ??
                (isPending
                    ? 'Pendiente de confirmación'
                    : 'Reserva confirmada'),
      date:
          base?.date ?? booking.bookingDate?.toIso8601String().substring(0, 10),
      time: base?.time ?? booking.time,
      publicReceiptUrl: base?.publicReceiptUrl,
      shareDescription: (isPending
          ? 'Tu solicitud de reserva en Conecta está pendiente de confirmación.'
          : 'Tu reserva en Conecta fue confirmada.'),
    ),
    referenceLabel: 'Reserva',
    referenceValue: booking.publicCode.isNotEmpty
        ? booking.publicCode
        : base?.confirmationCode ?? '${booking.id}',
  );
}

class BusinessReservationSheet extends StatefulWidget {
  const BusinessReservationSheet({
    required this.businessId,
    required this.options,
    this.businessName,
    super.key,
  });

  final String businessId;
  final String? businessName;
  final List<ReservableOption> options;

  @override
  State<BusinessReservationSheet> createState() =>
      _BusinessReservationSheetState();
}

class _BusinessReservationSheetState extends State<BusinessReservationSheet> {
  final _notesController = TextEditingController();
  ReservableOption? _option;
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);
  int _peopleCount = 2;

  @override
  void initState() {
    super.initState();
    _option = widget.options.firstOrNull;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final option = _option;
    final maxPeople = (option?.capacity ?? 12).clamp(1, 30).toDouble();
    final people = _peopleCount.toDouble().clamp(1.0, maxPeople);

    return BlocConsumer<ReservationCreateBloc, ReservationCreateState>(
      listenWhen: (previous, current) =>
          current.noticeToken != previous.noticeToken,
      listener: (context, state) async {
        if (state.notice == ReservationCreateNotice.created &&
            state.booking != null) {
          Navigator.of(context).pop(state.booking);
          return;
        }
        if (state.notice != ReservationCreateNotice.failed) return;
        final message = state.errorMessage ?? '';
        if (message.toLowerCase().contains('saldo')) {
          await showInsufficientBalanceDialog(context, description: message);
        }
      },
      builder: (context, state) {
        final submitting = state.status == ReservationCreateStatus.submitting;
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
            top: AppSpacing.sm,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.businessName == null
                      ? 'Reservar'
                      : 'Reservar en ${widget.businessName}',
                  style: AppTextStyles.title,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Opciones de reserva',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final item in widget.options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: ListTile(
                      key: ValueKey(item.id),
                      selected: item == option,
                      selectedTileColor: Theme.of(
                        context,
                      ).colorScheme.primaryContainer,
                      tileColor: Theme.of(context).colorScheme.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Icon(
                        item == option
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                      ),
                      title: Text(item.displayName),
                      subtitle: Text(
                        [
                          item.paymentLabel(),
                          if (item.capacity > 0)
                            'Hasta ${item.capacity} personas',
                        ].join(' · '),
                      ),
                      onTap: submitting
                          ? null
                          : () => setState(() => _option = item),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(_date.toIso8601String().substring(0, 10)),
                        onPressed: _pickDate,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.schedule),
                        label: Text(_time.format(context)),
                        onPressed: _pickTime,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text('Personas: ${people.round()}'),
                Slider(
                  min: 1,
                  max: maxPeople,
                  divisions: maxPeople <= 1 ? null : maxPeople.round() - 1,
                  value: people,
                  label: '${people.round()}',
                  onChanged: (value) =>
                      setState(() => _peopleCount = value.round()),
                ),
                TextField(
                  controller: _notesController,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Notas opcionales',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (state.status == ReservationCreateStatus.failure) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      state.errorMessage ?? 'No pudimos registrar la reserva.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                CiervoButton(
                  label: submitting
                      ? 'Confirmando'
                      : option?.requiresPrepayment == true
                      ? 'Reservar y pagar anticipo'
                      : 'Confirmar reserva',
                  icon: Icons.event_available,
                  state: submitting
                      ? CiervoButtonState.loading
                      : CiervoButtonState.normal,
                  onPressed: submitting ? null : _submit,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickDate() async {
    final value = await showCiervoDatePicker(
      context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      initialDate: _date,
      helpText: 'Selecciona la fecha',
    );
    if (value != null) setState(() => _date = value);
  }

  Future<void> _pickTime() async {
    final value = await showTimePicker(context: context, initialTime: _time);
    if (value != null) setState(() => _time = value);
  }

  void _submit() {
    final option = _option;
    if (option == null) return;
    final maxPeople = (option.capacity > 0 ? option.capacity : 12).clamp(1, 30);
    final peopleCount = _peopleCount.clamp(1, maxPeople);
    context.read<ReservationCreateBloc>().add(
      ReservationCreateRequested(
        businessId: widget.businessId,
        reservableOptionId: option.id,
        date: _date,
        time:
            '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}:00',
        peopleCount: peopleCount,
        notes: _notesController.text,
      ),
    );
  }
}
