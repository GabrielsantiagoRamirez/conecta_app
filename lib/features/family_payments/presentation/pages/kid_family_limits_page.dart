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
import '../bloc/kid_limits_bloc.dart';

class KidFamilyLimitsPage extends StatelessWidget {
  const KidFamilyLimitsPage({required this.kidId, super.key});

  final String kidId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          KidLimitsBloc(getIt<FamilyPaymentsRepository>(), kidId)
            ..add(const KidLimitsStarted()),
      child: const _KidFamilyLimitsView(),
    );
  }
}

class _KidFamilyLimitsView extends StatefulWidget {
  const _KidFamilyLimitsView();

  @override
  State<_KidFamilyLimitsView> createState() => _KidFamilyLimitsViewState();
}

class _KidFamilyLimitsViewState extends State<_KidFamilyLimitsView> {
  final _purchaseController = TextEditingController();
  final _dailyController = TextEditingController();
  final _monthlyController = TextEditingController();
  int _seenForm = 0;
  int _seenNotice = 0;

  @override
  void dispose() {
    _purchaseController.dispose();
    _dailyController.dispose();
    _monthlyController.dispose();
    super.dispose();
  }

  void _onState(KidLimitsState state) {
    if (state.formNonce != _seenForm && state.status == KidLimitsStatus.ready) {
      _seenForm = state.formNonce;
      _purchaseController.text = _text(state.limits.perPurchaseLimit);
      _dailyController.text = _text(state.limits.dailyLimit);
      _monthlyController.text = _text(state.limits.monthlyLimit);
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

  double? _parse(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));

  String _text(double? value) => value?.toString() ?? '';

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidLimitsBloc, KidLimitsState>(
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        final loading =
            state.status == KidLimitsStatus.initial ||
            state.status == KidLimitsStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Límites')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 3),
                )
              : state.status == KidLimitsStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar los límites',
                    description: state.errorMessage ?? '',
                    onRetry: () => context.read<KidLimitsBloc>().add(
                      const KidLimitsStarted(),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: pagePaddingOf(context),
                  child: CiervoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _limitField(
                          controller: _purchaseController,
                          label: 'Límite por compra (COP)',
                          icon: Icons.shopping_bag_outlined,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _limitField(
                          controller: _dailyController,
                          label: 'Límite diario (COP)',
                          icon: Icons.today_outlined,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _limitField(
                          controller: _monthlyController,
                          label: 'Límite mensual (COP)',
                          icon: Icons.calendar_month_outlined,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        CiervoButton(
                          label: state.saving
                              ? 'Guardando...'
                              : 'Guardar límites',
                          icon: Icons.save_outlined,
                          state: state.saving
                              ? CiervoButtonState.loading
                              : CiervoButtonState.normal,
                          onPressed: state.saving
                              ? null
                              : () => context.read<KidLimitsBloc>().add(
                                  KidLimitsSaveRequested(
                                    perPurchaseLimit: _parse(
                                      _purchaseController.text,
                                    ),
                                    dailyLimit: _parse(_dailyController.text),
                                    monthlyLimit: _parse(
                                      _monthlyController.text,
                                    ),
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

  Widget _limitField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
    );
  }
}
