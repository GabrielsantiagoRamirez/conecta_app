import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/family_payments_repository.dart';
import '../bloc/kid_schedule_bloc.dart';

class KidScheduleRulesPage extends StatelessWidget {
  const KidScheduleRulesPage({required this.kidId, super.key});

  final String kidId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          KidScheduleBloc(getIt<FamilyPaymentsRepository>(), kidId)
            ..add(const KidScheduleStarted()),
      child: const _KidScheduleRulesView(),
    );
  }
}

class _KidScheduleRulesView extends StatefulWidget {
  const _KidScheduleRulesView();

  @override
  State<_KidScheduleRulesView> createState() => _KidScheduleRulesViewState();
}

class _KidScheduleRulesViewState extends State<_KidScheduleRulesView> {
  TimeOfDay? _start;
  TimeOfDay? _end;
  final Set<int> _days = {};
  int _seenForm = 0;
  int _seenNotice = 0;

  static const _dayLabels = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  void _onState(KidScheduleState state) {
    if (state.formNonce != _seenForm &&
        state.status == KidScheduleStatus.ready) {
      _seenForm = state.formNonce;
      _start = _parseTime(state.startTime);
      _end = _parseTime(state.endTime);
      _days
        ..clear()
        ..addAll(state.allowedDays);
    }
    if (state.noticeNonce != _seenNotice) {
      _seenNotice = state.noticeNonce;
      final notice = state.notice;
      if (notice != null && notice.isNotEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      }
    }
  }

  TimeOfDay? _parseTime(String? value) {
    if (value == null || !value.contains(':')) return null;
    final parts = value.split(':');
    final hour = int.tryParse(parts.first);
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '0');
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _formatTime(TimeOfDay? time) {
    if (time == null) return '';
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _pickTime({required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (start ? _start : _end) ?? TimeOfDay.now(),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidScheduleBloc, KidScheduleState>(
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        final loading =
            state.status == KidScheduleStatus.initial ||
            state.status == KidScheduleStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Horarios')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 3),
                )
              : state.status == KidScheduleStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar los horarios',
                    description: state.errorMessage ?? '',
                    onRetry: () => context.read<KidScheduleBloc>().add(
                      const KidScheduleStarted(),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: pagePaddingOf(context),
                  child: CiervoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.access_time),
                          title: const Text('Hora inicio'),
                          subtitle: Text(
                            _formatTime(_start).isEmpty
                                ? 'Seleccionar'
                                : _formatTime(_start),
                          ),
                          onTap: () => _pickTime(start: true),
                        ),
                        ListTile(
                          leading: const Icon(Icons.access_time_filled),
                          title: const Text('Hora fin'),
                          subtitle: Text(
                            _formatTime(_end).isEmpty
                                ? 'Seleccionar'
                                : _formatTime(_end),
                          ),
                          onTap: () => _pickTime(start: false),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Días permitidos',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Wrap(
                          spacing: 8,
                          children: List.generate(7, (index) {
                            final day = index + 1;
                            final selected = _days.contains(day);
                            return FilterChip(
                              label: Text(_dayLabels[index]),
                              selected: selected,
                              onSelected: (value) => setState(() {
                                if (value) {
                                  _days.add(day);
                                } else {
                                  _days.remove(day);
                                }
                              }),
                            );
                          }),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        CiervoButton(
                          label: state.saving
                              ? 'Guardando...'
                              : 'Guardar horarios',
                          icon: Icons.save_outlined,
                          state: state.saving
                              ? CiervoButtonState.loading
                              : CiervoButtonState.normal,
                          onPressed: state.saving
                              ? null
                              : () => context.read<KidScheduleBloc>().add(
                                  KidScheduleSaveRequested(
                                    startTime: _formatTime(_start),
                                    endTime: _formatTime(_end),
                                    allowedDays: _days.toList(),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}
