import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/entities/universal_nfc_payment.dart';
import '../../domain/repositories/universal_nfc_repository.dart';
import '../bloc/universal_nfc_bloc.dart';
import '../widgets/saved_payment_method_tile.dart';
import 'add_payment_method_page.dart';

class PaymentMethodsPage extends StatelessWidget {
  const PaymentMethodsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => UniversalNfcMethodsBloc(getIt<UniversalNfcRepository>())
        ..add(UniversalNfcMethodsLoadRequested()),
      child: const _PaymentMethodsView(),
    );
  }
}

class _PaymentMethodsView extends StatelessWidget {
  const _PaymentMethodsView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<UniversalNfcMethodsBloc, UniversalNfcMethodsState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null || notice.isEmpty) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final bloc = context.read<UniversalNfcMethodsBloc>();
        return Scaffold(
          appBar: AppBar(title: const Text('Mis tarjetas')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openAdd(context),
            icon: const Icon(Icons.add_card_outlined),
            label: const Text('Agregar tarjeta'),
          ),
          body: RefreshIndicator(
            onRefresh: () => bloc.run(UniversalNfcMethodsLoadRequested()),
            child: state.loading
                ? const CiervoLoadingState()
                : ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      const CiervoCard(
                        child: Text(
                          'Visa y Mastercard se tokenizan con Mercado Pago. '
                          'Ciervo guarda marca, últimos 4 y un token — nunca PAN, CVV ni PIN. '
                          'El NFC físico de Ciervo identifica tu cuenta; no emula esta tarjeta en el Point.',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (state.errorMessage != null)
                        CiervoErrorState(
                          title: 'No pudimos cargar tus tarjetas',
                          description: state.errorMessage!,
                          onRetry: () =>
                              bloc.add(UniversalNfcMethodsLoadRequested()),
                        )
                      else if (state.methods.isEmpty)
                        CiervoEmptyState(
                          title: 'Sin tarjetas',
                          description:
                              'Agrega Visa o Mastercard para Tap Pay, Pass y Kids.',
                          icon: Icons.credit_card_outlined,
                          actionLabel: 'Agregar tarjeta',
                          onAction: () => _openAdd(context),
                        )
                      else
                        ...state.methods.map((method) {
                          final busy = state.busyId == method.id;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: CiervoCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                children: [
                                  SavedPaymentMethodTile(
                                    method: method,
                                    selected: method.isDefault,
                                    onTap: busy
                                        ? () {}
                                        : () => bloc.add(
                                            UniversalNfcMethodsSetDefaultRequested(
                                              method,
                                            ),
                                          ),
                                  ),
                                  if (method.isBankCard)
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton.icon(
                                        onPressed: busy
                                            ? null
                                            : () => _delete(context, method),
                                        icon: const Icon(Icons.delete_outline),
                                        label: const Text('Eliminar'),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 80),
                      CiervoButton(
                        label: 'Agregar Visa / Mastercard',
                        icon: Icons.add,
                        onPressed: () => _openAdd(context),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Future<void> _openAdd(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AddPaymentMethodPage()),
    );
    if (saved == true && context.mounted) {
      context.read<UniversalNfcMethodsBloc>().add(
        UniversalNfcMethodsLoadRequested(),
      );
    }
  }

  Future<void> _delete(BuildContext context, SavedPaymentMethod method) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitar tarjeta'),
        content: Text(
          '¿Eliminar ${method.label}? Ciervo no guarda el número completo; '
          'solo se borra el token.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    context.read<UniversalNfcMethodsBloc>().add(
      UniversalNfcMethodsDeleteRequested(method),
    );
  }
}
