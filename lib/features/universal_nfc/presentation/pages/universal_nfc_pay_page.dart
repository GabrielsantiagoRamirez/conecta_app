import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../payments/domain/repositories/payments_repository.dart';
import '../../domain/repositories/universal_nfc_repository.dart';
import '../bloc/universal_nfc_bloc.dart';
import '../widgets/payment_quote_summary_card.dart';
import '../widgets/saved_payment_method_tile.dart';
import 'add_payment_method_page.dart';
import 'payment_methods_page.dart';
import 'universal_nfc_session_page.dart';

class UniversalNfcPayPage extends StatelessWidget {
  const UniversalNfcPayPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => UniversalNfcPayBloc(
        getIt<UniversalNfcRepository>(),
        payments: getIt<PaymentsRepository>(),
      )..add(UniversalNfcPayStarted()),
      child: const _UniversalNfcPayView(),
    );
  }
}

class _UniversalNfcPayView extends StatefulWidget {
  const _UniversalNfcPayView();

  @override
  State<_UniversalNfcPayView> createState() => _UniversalNfcPayViewState();
}

class _UniversalNfcPayViewState extends State<_UniversalNfcPayView> {
  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    super.dispose();
  }

  double? get _amount => double.tryParse(
    _amountController.text.replaceAll(RegExp(r'[^\d.]'), ''),
  );

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<UniversalNfcPayBloc, UniversalNfcPayState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        final payment = state.payment;
        if (state.effect != UniversalNfcPayEffect.sessionReady ||
            payment == null) {
          return;
        }
        final merchant = _merchantController.text.trim();
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => UniversalNfcSessionPage(
              payment: payment,
              merchantLabel: merchant.isEmpty ? 'Comercio' : merchant,
            ),
          ),
        );
      },
      builder: (context, state) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final bloc = context.read<UniversalNfcPayBloc>();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Tap Pay'),
            leading: state.step == UniversalNfcPayStep.amount
                ? null
                : IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: state.loading
                        ? null
                        : () => bloc.add(UniversalNfcPayBackRequested()),
                  ),
          ),
          body: SafeArea(
            child: state.loading && state.step != UniversalNfcPayStep.summary
                ? const CiervoLoadingState()
                : RefreshIndicator(
                    onRefresh: state.step == UniversalNfcPayStep.methods
                        ? () => bloc.run(UniversalNfcPayMethodsRequested())
                        : () async {},
                    child: ListView(
                      padding: pagePaddingOf(context),
                      children: [
                        _heroHeader(context, isDark),
                        const SizedBox(height: AppSpacing.lg),
                        switch (state.step) {
                          UniversalNfcPayStep.amount => _amountStep(
                            context,
                            state,
                          ),
                          UniversalNfcPayStep.methods => _methodsStep(
                            context,
                            state,
                          ),
                          UniversalNfcPayStep.summary => _summaryStep(
                            context,
                            state,
                          ),
                        },
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _heroHeader(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final accent = isDark ? AppColors.primary : theme.colorScheme.primary;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidthOf(context)),
        child: CiervoCard(
          showGradientOverlay: isDark,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.nfc, size: 36, color: accent),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tap Pay',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'El NFC de Ciervo identifica tu cuenta (UID). '
                      'El cobro usa saldo o Visa/Mastercard tokenizada en Mercado Pago. '
                      'No acerques el plástico Ciervo al Point como si fuera tu Mastercard.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _amountStep(BuildContext context, UniversalNfcPayState state) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidthOf(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: Theme.of(context).textTheme.headlineSmall,
              decoration: InputDecoration(
                labelText: 'Monto',
                prefixText: '\$ ',
                suffixText: state.currency,
                prefixIcon: const Icon(Icons.payments_outlined),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _merchantController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Comercio (opcional)',
                prefixIcon: Icon(Icons.storefront_outlined),
                helperText: 'Referencia para tu historial.',
              ),
            ),
            if (state.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                state.errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            CiervoButton(
              label: 'Continuar',
              icon: Icons.arrow_forward,
              onPressed: () => context.read<UniversalNfcPayBloc>().add(
                UniversalNfcPayContinueRequested(_amount),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _methodsStep(BuildContext context, UniversalNfcPayState state) {
    final theme = Theme.of(context);
    final bloc = context.read<UniversalNfcPayBloc>();

    if (state.errorMessage != null) {
      return CiervoErrorState(
        title: 'No pudimos cargar métodos de pago',
        description: state.errorMessage!,
        onRetry: () => bloc.add(UniversalNfcPayMethodsRequested()),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidthOf(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Método de pago', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            if (state.methods.isEmpty)
              CiervoEmptyState(
                title: 'Sin medios de pago',
                description:
                    'Agrega Visa o Mastercard tokenizada, o recarga tu wallet.',
                icon: Icons.credit_card_outlined,
                actionLabel: 'Agregar tarjeta',
                onAction: () async {
                  final saved = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => const AddPaymentMethodPage(),
                    ),
                  );
                  if (saved == true && context.mounted) {
                    bloc.add(UniversalNfcPayMethodsRequested());
                  }
                },
              )
            else
              CiervoCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: state.methods
                      .map(
                        (method) => SavedPaymentMethodTile(
                          method: method,
                          selected: state.selectedMethod?.id == method.id,
                          onTap: () =>
                              bloc.add(UniversalNfcPayMethodSelected(method)),
                        ),
                      )
                      .toList(),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            CiervoButton(
              label: 'Gestionar tarjetas',
              icon: Icons.credit_card_outlined,
              variant: CiervoButtonVariant.secondary,
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => const PaymentMethodsPage(),
                  ),
                );
                if (context.mounted) {
                  bloc.add(UniversalNfcPayMethodsRequested());
                }
              },
            ),
            const SizedBox(height: AppSpacing.xl),
            CiervoButton(
              label: 'Ver resumen',
              icon: Icons.receipt_long_outlined,
              state: state.loading
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: state.methods.isEmpty || state.loading
                  ? null
                  : () => bloc.add(UniversalNfcPayQuoteRequested(_amount)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryStep(BuildContext context, UniversalNfcPayState state) {
    final quote = state.quote;
    if (quote == null) {
      return const CiervoLoadingState(itemCount: 2);
    }
    final bloc = context.read<UniversalNfcPayBloc>();

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidthOf(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PaymentQuoteSummaryCard(
              quote: quote,
              subtitle: _merchantController.text.trim().isEmpty
                  ? null
                  : _merchantController.text.trim(),
            ),
            if (state.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                state.errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            CiervoButton(
              label: state.loading ? 'Preparando NFC...' : 'Confirmar y pagar',
              icon: Icons.nfc,
              state: state.loading
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: !quote.sufficientFunds || state.loading
                  ? null
                  : () => bloc.add(
                      UniversalNfcPayCreateRequested(
                        amount: _amount,
                        merchantName: _merchantController.text,
                      ),
                    ),
            ),
            if (!quote.sufficientFunds) ...[
              const SizedBox(height: AppSpacing.sm),
              CiervoButton(
                label: 'Ir a recargar wallet',
                variant: CiervoButtonVariant.secondary,
                icon: Icons.account_balance_wallet_outlined,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
