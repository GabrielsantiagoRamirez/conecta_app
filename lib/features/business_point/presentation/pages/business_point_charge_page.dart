import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../data/business_point_repository.dart';
import '../../domain/business_point_models.dart';
import '../bloc/business_point_bloc.dart';

class BusinessPointChargePage extends StatelessWidget {
  const BusinessPointChargePage({this.businessId, super.key});

  final int? businessId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          BusinessPointBloc(getIt<BusinessPointRepository>())
            ..add(BusinessPointStarted(businessId)),
      child: const _BusinessPointChargeView(),
    );
  }
}

class _BusinessPointChargeView extends StatefulWidget {
  const _BusinessPointChargeView();

  @override
  State<_BusinessPointChargeView> createState() =>
      _BusinessPointChargeViewState();
}

class _BusinessPointChargeViewState extends State<_BusinessPointChargeView> {
  final _amount = TextEditingController();
  final _description = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _refresh() {
    return context.read<BusinessPointBloc>().run(
      BusinessPointTerminalsRequested(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BusinessPointBloc, BusinessPointState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Datáfono Point')),
          body: state.loading
              ? const CiervoLoadingState()
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      const CiervoCard(
                        child: Text(
                          'Empujá el cobro al Point del comercio. El cliente paga '
                          'con su tarjeta bancaria, chip, contactless o QR del terminal. '
                          'El plástico NFC Ciervo no se acerca al datáfono: no emula Mastercard.',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (state.errorMessage != null) ...[
                        CiervoErrorState(
                          title: 'No se pudo completar',
                          description: state.errorMessage!,
                          onRetry: state.order == null ? _refresh : null,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (state.order != null)
                        _orderView(context, state)
                      else
                        _form(context, state),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _form(BuildContext context, BusinessPointState state) {
    final chargeable = state.terminals?.chargeable ?? const <PointTerminal>[];
    final bloc = context.read<BusinessPointBloc>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.clubs.length > 1)
          DropdownButtonFormField<int>(
            value: state.businessId,
            decoration: const InputDecoration(labelText: 'Comercio'),
            items: state.clubs
                .map(
                  (club) => DropdownMenuItem(
                    value: club.id,
                    child: Text(club.name),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              bloc.add(BusinessPointBusinessSelected(value));
            },
          ),
        if (state.clubs.length > 1) const SizedBox(height: AppSpacing.md),
        if (state.businessId == null)
          const CiervoEmptyState(
            title: 'Sin comercio',
            description:
                'Esta cuenta no tiene un negocio asignado para el datáfono.',
            icon: Icons.storefront_outlined,
          )
        else if (chargeable.isEmpty)
          CiervoEmptyState(
            title: 'Sin Point en modo PDV',
            description:
                'No hay terminales listos. El Point debe estar en modo PDV '
                '(no STANDALONE) y la cuenta Mercado Pago debe ser la dueña del aparato.',
            icon: Icons.point_of_sale_outlined,
            actionLabel: 'Actualizar terminales',
            onAction: _refresh,
          )
        else ...[
          DropdownButtonFormField<String>(
            value: state.terminal?.terminalId,
            decoration: const InputDecoration(
              labelText: 'Terminal',
              helperText: 'Id Mercado Pago (TIPO__SERIAL). No lo inventes.',
            ),
            items: chargeable
                .map(
                  (item) => DropdownMenuItem(
                    value: item.terminalId,
                    child: Text(item.label),
                  ),
                )
                .toList(),
            onChanged: (value) =>
                bloc.add(BusinessPointTerminalSelected(value)),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Monto',
              prefixText: '${state.terminals?.currency ?? ''} ',
              helperText: 'Entero, sin decimales (CLP/COP).',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Descripción (opcional)',
              hintText: 'Mesa 4',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Imprimir ticket en el Point'),
            value: state.printTicket,
            onChanged: (value) => bloc.add(BusinessPointPrintChanged(value)),
          ),
          const SizedBox(height: AppSpacing.md),
          CiervoButton(
            label: state.charging ? 'Enviando al Point' : 'Cobrar en datáfono',
            icon: Icons.point_of_sale,
            state: state.charging
                ? CiervoButtonState.loading
                : CiervoButtonState.normal,
            onPressed: state.charging
                ? null
                : () => bloc.add(
                    BusinessPointChargeRequested(
                      amountText: _amount.text,
                      description: _description.text,
                    ),
                  ),
          ),
        ],
      ],
    );
  }

  Widget _orderView(BuildContext context, BusinessPointState state) {
    final order = state.order!;
    final theme = Theme.of(context);
    final bloc = context.read<BusinessPointBloc>();
    return CiervoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(order.statusLabel, style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${order.currency} ${order.amount.toStringAsFixed(0)}',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Terminal: ${order.terminalId}'),
          if ((order.description ?? '').isNotEmpty) Text(order.description!),
          if ((order.statusDetail ?? '').isNotEmpty) Text(order.statusDetail!),
          const SizedBox(height: AppSpacing.sm),
          Text(
            order.isProcessed
                ? 'Pago confirmado. El cliente usó su tarjeta bancaria en el Point.'
                : order.isAtTerminal
                ? 'Ya está en el aparato. Si hay que anular, cancelá en el Point.'
                : 'El monto ya está en el datáfono. Pedile al cliente que pague ahí.',
            style: theme.textTheme.bodyMedium,
          ),
          if (!order.isTerminalState) ...[
            const SizedBox(height: AppSpacing.md),
            const Center(child: CircularProgressIndicator()),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (order.canCancelFromApp)
            CiervoButton(
              label: 'Cancelar orden',
              variant: CiervoButtonVariant.danger,
              icon: Icons.cancel_outlined,
              state: state.charging
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: state.charging
                  ? null
                  : () => bloc.add(BusinessPointCancelRequested()),
            ),
          if (order.isTerminalState) ...[
            CiervoButton(
              label: 'Nuevo cobro',
              icon: Icons.add,
              onPressed: () {
                _amount.clear();
                _description.clear();
                bloc.add(BusinessPointResetRequested());
              },
            ),
          ],
        ],
      ),
    );
  }
}
