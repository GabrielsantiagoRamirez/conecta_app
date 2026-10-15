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
import '../bloc/kid_auto_payment_bloc.dart';

class KidAutoPaymentPage extends StatelessWidget {
  const KidAutoPaymentPage({required this.kidId, super.key});

  final String kidId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          KidAutoPaymentBloc(getIt<FamilyPaymentsRepository>(), kidId)
            ..add(const KidAutoPaymentStarted()),
      child: const _KidAutoPaymentView(),
    );
  }
}

class _KidAutoPaymentView extends StatefulWidget {
  const _KidAutoPaymentView();

  @override
  State<_KidAutoPaymentView> createState() => _KidAutoPaymentViewState();
}

class _KidAutoPaymentViewState extends State<_KidAutoPaymentView> {
  final _maxAmountController = TextEditingController();
  bool _enabled = false;
  int _seenForm = 0;
  int _seenNotice = 0;

  @override
  void dispose() {
    _maxAmountController.dispose();
    super.dispose();
  }

  void _onState(KidAutoPaymentState state) {
    if (state.formNonce != _seenForm &&
        state.status == KidAutoPaymentStatus.ready) {
      _seenForm = state.formNonce;
      _enabled = state.enabled;
      _maxAmountController.text = state.maxAutomaticAmount?.toString() ?? '';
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

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidAutoPaymentBloc, KidAutoPaymentState>(
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        final loading =
            state.status == KidAutoPaymentStatus.initial ||
            state.status == KidAutoPaymentStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Pago automático')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 2),
                )
              : state.status == KidAutoPaymentStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar la configuración',
                    description: state.errorMessage ?? '',
                    onRetry: () => context.read<KidAutoPaymentBloc>().add(
                      const KidAutoPaymentStarted(),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: pagePaddingOf(context),
                  child: CiervoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SwitchListTile(
                          title: const Text('Pago automático'),
                          subtitle: const Text(
                            'Usa tu tarjeta cuando el menor no tenga saldo.',
                          ),
                          value: _enabled,
                          onChanged: (value) =>
                              setState(() => _enabled = value),
                        ),
                        TextField(
                          controller: _maxAmountController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Monto máximo automático (COP)',
                            prefixIcon: Icon(Icons.payments_outlined),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        CiervoButton(
                          label: state.saving ? 'Guardando...' : 'Guardar',
                          icon: Icons.save_outlined,
                          state: state.saving
                              ? CiervoButtonState.loading
                              : CiervoButtonState.normal,
                          onPressed: state.saving
                              ? null
                              : () => context.read<KidAutoPaymentBloc>().add(
                                  KidAutoPaymentSaveRequested(
                                    enabled: _enabled,
                                    maxAutomaticAmount: double.tryParse(
                                      _maxAmountController.text
                                          .trim()
                                          .replaceAll(',', '.'),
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
}
