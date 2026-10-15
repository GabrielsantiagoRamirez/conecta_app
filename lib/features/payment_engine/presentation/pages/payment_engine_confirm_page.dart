import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../data/payment_engine_repository.dart';
import '../../domain/payment_engine_models.dart';
import '../bloc/payment_engine_bloc.dart';

class PaymentEngineConfirmPage extends StatelessWidget {
  const PaymentEngineConfirmPage({required this.request, super.key});

  final PaymentEngineRequest request;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentEngineBloc(
        getIt<PaymentEngineRepository>(),
        request: request,
      ),
      child: const _PaymentEngineConfirmView(),
    );
  }
}

class _PaymentEngineConfirmView extends StatefulWidget {
  const _PaymentEngineConfirmView();

  @override
  State<_PaymentEngineConfirmView> createState() =>
      _PaymentEngineConfirmViewState();
}

class _PaymentEngineConfirmViewState extends State<_PaymentEngineConfirmView> {
  late final TextEditingController _amount;

  @override
  void initState() {
    super.initState();
    final request = context.read<PaymentEngineBloc>().state.request;
    _amount = TextEditingController(
      text: (request?.displayAmount ?? 0).toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PaymentEngineBloc, PaymentEngineState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        if (state.effect == PaymentEngineEffect.failed &&
            state.errorMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
        if (state.effect == PaymentEngineEffect.amountUpdated &&
            state.request != null) {
          _amount.text = state.request!.displayAmount.toStringAsFixed(0);
        }
        if (state.effect == PaymentEngineEffect.paid) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Pago realizado.')));
          Navigator.of(context).pop(true);
        }
        if (state.effect == PaymentEngineEffect.rejected) {
          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        final request = state.request;
        if (request == null) {
          return const Scaffold(body: SizedBox.shrink());
        }
        final busy = state.busy;
        return Scaffold(
          appBar: AppBar(title: const Text('Confirmar pago')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              CiervoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      request.counterpartyName,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(request.concept ?? 'Pago Ciervo'),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      DisplayFormatters.formatMoney(
                        request.displayAmount,
                        currency: request.currency,
                      ),
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text('Estado: ${request.statusLabel}'),
                    const Text('Medio: wallet Ciervo'),
                    if (request.canEditAmount) ...[
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _amount,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Ajustar monto',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      CiervoButton(
                        label: busy ? 'Guardando…' : 'Actualizar monto',
                        icon: Icons.edit_outlined,
                        variant: CiervoButtonVariant.secondary,
                        onPressed: busy ? null : () => _saveAmount(request.id),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (request.needsAuthorization)
                CiervoButton(
                  label: busy ? 'Autorizando…' : 'Autorizar',
                  icon: Icons.verified_user_outlined,
                  onPressed: busy ? null : () => _authorize(request.id),
                )
              else if (request.isPayable)
                CiervoButton(
                  label: busy ? 'Pagando…' : 'Pagar',
                  icon: Icons.check,
                  onPressed: busy ? null : () => _pay(request.id),
                ),
              const SizedBox(height: AppSpacing.sm),
              CiervoButton(
                label: 'Rechazar',
                icon: Icons.close,
                variant: CiervoButtonVariant.secondary,
                onPressed: busy ? null : () => _reject(request.id),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _saveAmount(int id) async {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.')) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un monto válido.')),
      );
      return;
    }
    await context.read<PaymentEngineBloc>().run(
      PaymentEngineUpdateAmountRequested(id: id, amount: amount),
    );
  }

  Future<void> _pay(int id) async {
    await context.read<PaymentEngineBloc>().run(PaymentEnginePayRequested(id));
  }

  Future<void> _authorize(int id) async {
    await context.read<PaymentEngineBloc>().run(
      PaymentEngineAuthorizeRequested(id),
    );
  }

  Future<void> _reject(int id) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Rechazar'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Motivo'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Rechazar'),
            ),
          ],
        );
      },
    );
    if (reason == null || !mounted) return;
    await context.read<PaymentEngineBloc>().run(
      PaymentEngineRejectRequested(id, reason: reason),
    );
  }
}
