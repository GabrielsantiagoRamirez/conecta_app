import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../domain/repositories/family_payments_repository.dart';
import '../bloc/kid_approval_rules_bloc.dart';

class KidApprovalRulesPage extends StatelessWidget {
  const KidApprovalRulesPage({required this.kidId, super.key});

  final String kidId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidApprovalRulesBloc(
        getIt<FamilyPaymentsRepository>(),
        getIt<KidsRepository>(),
        kidId,
      )..add(const KidApprovalRulesStarted()),
      child: const _KidApprovalRulesView(),
    );
  }
}

class _KidApprovalRulesView extends StatefulWidget {
  const _KidApprovalRulesView();

  @override
  State<_KidApprovalRulesView> createState() => _KidApprovalRulesViewState();
}

class _KidApprovalRulesViewState extends State<_KidApprovalRulesView> {
  final _thresholdController = TextEditingController();
  final Set<int> _alwaysApproved = {};
  final Set<int> _alwaysManual = {};
  int _seenForm = 0;
  int _seenNotice = 0;

  @override
  void dispose() {
    _thresholdController.dispose();
    super.dispose();
  }

  void _onState(KidApprovalRulesState state) {
    if (state.formNonce != _seenForm &&
        state.status == KidApprovalRulesStatus.ready) {
      _seenForm = state.formNonce;
      _thresholdController.text =
          state.requireApprovalFromAmount?.toString() ?? '';
      _alwaysApproved
        ..clear()
        ..addAll(state.alwaysApprovedCategoryIds);
      _alwaysManual
        ..clear()
        ..addAll(state.alwaysManualCategoryIds);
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

  int _categoryId(Map<String, dynamic> item) =>
      int.tryParse('${item['categoryId'] ?? item['id']}') ?? 0;

  String _categoryName(Map<String, dynamic> item) =>
      '${item['name'] ?? item['displayName'] ?? 'Categoría'}';

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidApprovalRulesBloc, KidApprovalRulesState>(
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        final loading =
            state.status == KidApprovalRulesStatus.initial ||
            state.status == KidApprovalRulesStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Reglas de aprobación')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 3),
                )
              : state.status == KidApprovalRulesStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar las reglas',
                    description: state.errorMessage ?? '',
                    onRetry: () => context.read<KidApprovalRulesBloc>().add(
                      const KidApprovalRulesStarted(),
                    ),
                  ),
                )
              : ListView(
                  padding: pagePaddingOf(context),
                  children: [
                    CiervoCard(
                      child: TextField(
                        controller: _thresholdController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Requerir aprobación desde (COP)',
                          prefixIcon: Icon(Icons.price_check_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Categorías siempre aprobadas',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          ...state.categories.map((item) {
                            final id = _categoryId(item);
                            return CheckboxListTile(
                              value: _alwaysApproved.contains(id),
                              onChanged: (value) => setState(() {
                                if (value == true) {
                                  _alwaysApproved.add(id);
                                  _alwaysManual.remove(id);
                                } else {
                                  _alwaysApproved.remove(id);
                                }
                              }),
                              title: Text(_categoryName(item)),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Categorías siempre manuales',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          ...state.categories.map((item) {
                            final id = _categoryId(item);
                            return CheckboxListTile(
                              value: _alwaysManual.contains(id),
                              onChanged: (value) => setState(() {
                                if (value == true) {
                                  _alwaysManual.add(id);
                                  _alwaysApproved.remove(id);
                                } else {
                                  _alwaysManual.remove(id);
                                }
                              }),
                              title: Text(_categoryName(item)),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    CiervoButton(
                      label: state.saving ? 'Guardando...' : 'Guardar reglas',
                      icon: Icons.save_outlined,
                      state: state.saving
                          ? CiervoButtonState.loading
                          : CiervoButtonState.normal,
                      onPressed: state.saving
                          ? null
                          : () => context.read<KidApprovalRulesBloc>().add(
                              KidApprovalRulesSaveRequested(
                                requireApprovalFromAmount: double.tryParse(
                                  _thresholdController.text.trim().replaceAll(
                                    ',',
                                    '.',
                                  ),
                                ),
                                alwaysApprovedCategoryIds: _alwaysApproved
                                    .toList(),
                                alwaysManualCategoryIds: _alwaysManual.toList(),
                              ),
                            ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
