import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/kids_repository.dart';
import '../bloc/child_spending_limits_bloc.dart';

class ChildSpendingLimitsPage extends StatelessWidget {
  const ChildSpendingLimitsPage({required this.childId, super.key});

  final String childId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ChildSpendingLimitsBloc(
        getIt<KidsRepository>(),
        childId: childId,
      )..add(ChildSpendingLimitsStarted()),
      child: const _ChildSpendingLimitsView(),
    );
  }
}

class _ChildSpendingLimitsView extends StatefulWidget {
  const _ChildSpendingLimitsView();

  @override
  State<_ChildSpendingLimitsView> createState() =>
      _ChildSpendingLimitsViewState();
}

class _ChildSpendingLimitsViewState extends State<_ChildSpendingLimitsView> {
  final _dailyController = TextEditingController();
  final _weeklyController = TextEditingController();
  final _monthlyController = TextEditingController();
  int _seenLoadId = 0;
  int _seenEffectId = 0;

  @override
  void dispose() {
    _dailyController.dispose();
    _weeklyController.dispose();
    _monthlyController.dispose();
    super.dispose();
  }

  void _applyLimits(Map<String, dynamic> data) {
    _dailyController.text = _text(data['dailyLimit'] ?? data['daily']);
    _weeklyController.text = _text(data['weeklyLimit'] ?? data['weekly']);
    _monthlyController.text = _text(data['monthlyLimit'] ?? data['monthly']);
  }

  String _text(dynamic value) {
    if (value == null) return '';
    return value.toString();
  }

  void _save() {
    context.read<ChildSpendingLimitsBloc>().add(
      ChildSpendingLimitsSave(
        daily: _dailyController.text,
        weekly: _weeklyController.text,
        monthly: _monthlyController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChildSpendingLimitsBloc, ChildSpendingLimitsState>(
      listenWhen: (previous, current) =>
          previous.loadId != current.loadId ||
          previous.effectId != current.effectId,
      listener: (context, state) {
        if (state.loadId != _seenLoadId) {
          _seenLoadId = state.loadId;
          final limits = state.limits;
          if (limits != null) _applyLimits(limits);
        }
        if (state.effectId != _seenEffectId) {
          _seenEffectId = state.effectId;
          final message = state.actionMessage;
          if (message != null && message.isNotEmpty) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(message)));
          }
        }
      },
      builder: (context, state) {
        final loading =
            state.status == ChildSpendingLimitsStatus.initial ||
            state.status == ChildSpendingLimitsStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Límites de gasto')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 3),
                )
              : state.status == ChildSpendingLimitsStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar limites',
                    description: state.errorMessage ?? 'Inténtalo de nuevo.',
                    onRetry: () => context.read<ChildSpendingLimitsBloc>().add(
                      ChildSpendingLimitsStarted(),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: pagePaddingOf(context),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: maxContentWidthOf(context),
                      ),
                      child: CiervoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Define cuanto puede gastar el menor por periodo.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            TextField(
                              controller: _dailyController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Limite diario (COP)',
                                prefixIcon: Icon(Icons.today_outlined),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextField(
                              controller: _weeklyController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Limite semanal (COP)',
                                prefixIcon: Icon(Icons.date_range_outlined),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextField(
                              controller: _monthlyController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Limite mensual (COP)',
                                prefixIcon: Icon(Icons.calendar_month_outlined),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            CiervoButton(
                              label: state.saving
                                  ? 'Guardando'
                                  : 'Guardar limites',
                              icon: Icons.save_outlined,
                              state: state.saving
                                  ? CiervoButtonState.loading
                                  : CiervoButtonState.normal,
                              onPressed: state.saving ? null : _save,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
