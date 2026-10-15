import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../bloc/marketplace_checkout_bloc.dart';

class MarketplaceCheckoutPage extends StatelessWidget {
  const MarketplaceCheckoutPage({
    required this.promotionId,
    this.initialQuantity = 1,
    this.initialPaymentMethod = 'CIERVO',
    super.key,
  });

  final int promotionId;
  final int initialQuantity;
  final String initialPaymentMethod;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          MarketplaceCheckoutBloc(getIt<MarketplaceRepository>())
            ..add(
              MarketplaceCheckoutLoad(
                promotionId: promotionId,
                quantity: initialQuantity,
                paymentMethod: initialPaymentMethod,
              ),
            ),
      child: const _MarketplaceCheckoutView(),
    );
  }
}

class _MarketplaceCheckoutView extends StatelessWidget {
  const _MarketplaceCheckoutView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MarketplaceCheckoutBloc, MarketplaceCheckoutState>(
      listenWhen: (previous, next) => previous.noticeSeq != next.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
        if (state.order != null) context.go('/marketplace/orders');
      },
      builder: (context, state) {
        return _CheckoutBody(state: state);
      },
    );
  }
}

class _CheckoutBody extends StatelessWidget {
  const _CheckoutBody({required this.state});

  final MarketplaceCheckoutState state;

  @override
  Widget build(BuildContext context) {
    final loading =
        state.status == MarketplaceCheckoutStatus.loading ||
        state.status == MarketplaceCheckoutStatus.initial;
    if (loading) {
      return const Scaffold(
        body: Center(child: CiervoLoadingState(itemCount: 3)),
      );
    }
    if (state.status == MarketplaceCheckoutStatus.failure ||
        state.promo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: CiervoErrorState(
          title: 'No pudimos preparar el pago',
          description: state.errorMessage ?? 'Intenta de nuevo.',
          onRetry: () => context.read<MarketplaceCheckoutBloc>().add(
            MarketplaceCheckoutLoad(
              promotionId: state.promotionId,
              quantity: state.quantity,
              paymentMethod: state.paymentMethod,
            ),
          ),
        ),
      );
    }

    final promo = state.promo!;
    final benefits = state.benefits;
    final bloc = context.read<MarketplaceCheckoutBloc>();

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(promo.title, style: AppTextStyles.title),
          Text(promo.businessName, style: AppTextStyles.bodyMuted),
          const SizedBox(height: AppSpacing.lg),
          Text('Método de pago', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              for (final method in const ['CIERVO', 'CONTACT', 'PENDING'])
                ChoiceChip(
                  label: Text(method),
                  selected: state.paymentMethod == method,
                  onSelected: (_) => bloc.add(
                    MarketplaceCheckoutSetPaymentMethod(method),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Text('Cantidad'),
              const Spacer(),
              IconButton(
                onPressed: state.quantity <= 1
                    ? null
                    : () => bloc.add(
                        MarketplaceCheckoutSetQuantity(state.quantity - 1),
                      ),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('${state.quantity}', style: AppTextStyles.title),
              IconButton(
                onPressed: () => bloc.add(
                  MarketplaceCheckoutSetQuantity(state.quantity + 1),
                ),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          if (benefits != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  _Row(
                    'Subtotal',
                    DisplayFormatters.formatMoney(
                      benefits.subtotal,
                      currency: benefits.currency,
                    ),
                  ),
                  _Row(
                    'Descuento',
                    DisplayFormatters.formatMoney(
                      benefits.discount,
                      currency: benefits.currency,
                    ),
                  ),
                  _Row(
                    'Cashback',
                    DisplayFormatters.formatMoney(
                      benefits.cashback,
                      currency: benefits.currency,
                    ),
                  ),
                  _Row('Puntos', '${benefits.totalPoints}'),
                  const Divider(),
                  _Row(
                    'Total',
                    DisplayFormatters.formatMoney(
                      benefits.totalPay,
                      currency: benefits.currency,
                    ),
                    emphasize: true,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          CiervoButton(
            label: state.submitting ? 'Procesando…' : 'Confirmar compra',
            icon: Icons.lock_outline,
            onPressed: state.submitting
                ? null
                : () => bloc.add(const MarketplaceCheckoutSubmit()),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.emphasize = false});

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: emphasize ? AppTextStyles.label : AppTextStyles.bodyMuted,
            ),
          ),
          Text(
            value,
            style: emphasize
                ? AppTextStyles.label.copyWith(color: AppColors.primary)
                : AppTextStyles.body,
          ),
        ],
      ),
    );
  }
}
