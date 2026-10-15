import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../domain/repositories/universal_nfc_repository.dart';
import '../bloc/universal_nfc_bloc.dart';
import '../widgets/payment_quote_summary_card.dart';
import '../widgets/saved_payment_method_tile.dart';
import 'universal_nfc_session_page.dart';

/// Pago NFC Universal para cuenta Kids (wallet + aprobación tutor si aplica).
class KidUniversalNfcPayPage extends StatelessWidget {
  const KidUniversalNfcPayPage({
    required this.businessId,
    required this.businessName,
    this.merchantId,
    super.key,
  });

  final String businessId;
  final String businessName;
  final int? merchantId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidUniversalNfcPayBloc(
        getIt<UniversalNfcRepository>(),
        kids: getIt<KidMeRepository>(),
        session: getIt<SessionManager>(),
        businessId: businessId,
        businessName: businessName,
        merchantId: merchantId,
      )..add(KidUniversalNfcPayStarted()),
      child: _KidUniversalNfcPayView(businessName: businessName),
    );
  }
}

class _KidUniversalNfcPayView extends StatefulWidget {
  const _KidUniversalNfcPayView({required this.businessName});

  final String businessName;

  @override
  State<_KidUniversalNfcPayView> createState() => _KidUniversalNfcPayViewState();
}

class _KidUniversalNfcPayViewState extends State<_KidUniversalNfcPayView> {
  final _amountController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  double? get _amount => double.tryParse(
    _amountController.text.replaceAll(RegExp(r'[^\d.]'), ''),
  );

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidUniversalNfcPayBloc, KidUniversalNfcPayState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        final payment = state.payment;
        if (state.effect != KidUniversalNfcPayEffect.sessionReady ||
            payment == null) {
          return;
        }
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => UniversalNfcSessionPage(
              payment: payment,
              merchantLabel: widget.businessName,
            ),
          ),
        );
      },
      builder: (context, state) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final bloc = context.read<KidUniversalNfcPayBloc>();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Tap Pay'),
            leading: state.step == KidUniversalNfcPayStep.amount
                ? null
                : IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: state.loading
                        ? null
                        : () => bloc.add(KidUniversalNfcPayBackRequested()),
                  ),
          ),
          body: SafeArea(
            child: state.loading && state.step == KidUniversalNfcPayStep.amount
                ? const CiervoLoadingState()
                : ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      _heroHeader(context, isDark),
                      const SizedBox(height: AppSpacing.lg),
                      switch (state.step) {
                        KidUniversalNfcPayStep.amount => _amountStep(
                          context,
                          state,
                        ),
                        KidUniversalNfcPayStep.summary => _summaryStep(
                          context,
                          state,
                        ),
                      },
                    ],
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
                      widget.businessName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Acerca tu dispositivo al datáfono. Si tu tutor debe aprobar, te avisaremos.',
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

  Widget _amountStep(BuildContext context, KidUniversalNfcPayState state) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidthOf(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CiervoCard(
              padding: EdgeInsets.zero,
              child: SavedPaymentMethodTile(
                method: kidWalletPaymentMethod,
                selected: true,
                onTap: () {},
              ),
            ),
            const SizedBox(height: AppSpacing.md),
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
              state: state.loading
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: state.loading
                  ? null
                  : () => context.read<KidUniversalNfcPayBloc>().add(
                      KidUniversalNfcPayQuoteRequested(_amount),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryStep(BuildContext context, KidUniversalNfcPayState state) {
    final quote = state.quote;
    if (quote == null) {
      return const CiervoLoadingState(itemCount: 2);
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidthOf(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PaymentQuoteSummaryCard(
              quote: quote,
              subtitle: widget.businessName,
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
                  : () => context.read<KidUniversalNfcPayBloc>().add(
                      KidUniversalNfcPayCreateRequested(_amount),
                    ),
            ),
            if (!quote.sufficientFunds) ...[
              const SizedBox(height: AppSpacing.sm),
              CiervoButton(
                label: 'Pedir a mi tutor',
                variant: CiervoButtonVariant.secondary,
                icon: Icons.family_restroom_outlined,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
