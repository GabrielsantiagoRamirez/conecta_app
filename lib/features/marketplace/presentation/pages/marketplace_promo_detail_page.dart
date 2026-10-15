import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/ciervo_share.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../media/presentation/authenticated_media_image.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../bloc/marketplace_promo_detail_bloc.dart';

class MarketplacePromoDetailPage extends StatelessWidget {
  const MarketplacePromoDetailPage({required this.promotionId, super.key});

  final int promotionId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          MarketplacePromoDetailBloc(getIt<MarketplaceRepository>())
            ..add(MarketplacePromoDetailLoad(promotionId)),
      child: const _MarketplacePromoDetailView(),
    );
  }
}

class _MarketplacePromoDetailView extends StatelessWidget {
  const _MarketplacePromoDetailView();

  Future<void> _share(BuildContext context, MarketplacePromoDetailState state) async {
    final promo = state.promo;
    if (promo == null) return;
    context.read<MarketplacePromoDetailBloc>().add(
      const MarketplacePromoDetailShare(),
    );
    await CiervoShare.shareText(
      '${promo.title} en ${promo.businessName} · CIERVO Marketplace',
      subject: promo.title,
    );
  }

  Future<void> _reserve(BuildContext context, MarketplacePromoDetailState state) async {
    final promo = state.promo;
    if (promo == null) return;
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      initialDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 20, minute: 0),
    );
    if (!context.mounted) return;
    context.read<MarketplacePromoDetailBloc>().add(
      MarketplacePromoDetailReserve(
        date: date,
        time: time == null
            ? null
            : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MarketplacePromoDetailBloc, MarketplacePromoDetailState>(
      listenWhen: (previous, next) => previous.noticeSeq != next.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        return _PromoBody(
          state: state,
          onShare: () => _share(context, state),
          onReserve: () => _reserve(context, state),
        );
      },
    );
  }
}

class _PromoBody extends StatelessWidget {
  const _PromoBody({
    required this.state,
    required this.onShare,
    required this.onReserve,
  });

  final MarketplacePromoDetailState state;
  final VoidCallback onShare;
  final VoidCallback onReserve;

  @override
  Widget build(BuildContext context) {
    final loading =
        state.status == MarketplacePromoDetailStatus.loading ||
        state.status == MarketplacePromoDetailStatus.initial;
    if (loading) {
      return const Scaffold(
        body: Center(child: CiervoLoadingState(itemCount: 3)),
      );
    }
    if (state.status == MarketplacePromoDetailStatus.failure ||
        state.promo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Promoción')),
        body: CiervoErrorState(
          title: 'No pudimos cargar la promo',
          description: state.errorMessage ?? 'Intenta de nuevo.',
          onRetry: () => context.read<MarketplacePromoDetailBloc>().add(
            MarketplacePromoDetailLoad(state.promotionId),
          ),
        ),
      );
    }

    final promo = state.promo!;
    final price = promo.offerPrice ?? promo.price;
    final benefits = state.benefits;
    final bloc = context.read<MarketplacePromoDetailBloc>();

    return Scaffold(
      appBar: AppBar(
        title: Text(promo.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            onPressed: state.favoriteBusy
                ? null
                : () => bloc.add(const MarketplacePromoDetailToggleFavorite()),
            icon: promo.isFavorite
                ? Image.asset(
                    'assets/notifications/ciervo_logo_gold.png',
                    width: 22,
                    height: 22,
                    errorBuilder: (_, _, _) =>
                        Icon(Icons.pets, color: AppColors.primary),
                  )
                : const Icon(Icons.pets_outlined),
            color: promo.isFavorite ? AppColors.primary : null,
          ),
          IconButton(onPressed: onShare, icon: const Icon(Icons.share_outlined)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: promo.imageUrl.isNotEmpty
                  ? AuthenticatedMediaImage(
                      mediaId: promo.imageUrl,
                      fit: BoxFit.cover,
                      errorWidget: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF1A1712), Color(0xFF0D0D0D)],
                          ),
                        ),
                      ),
                    )
                  : const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF1A1712), Color(0xFF0D0D0D)],
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(promo.title, style: AppTextStyles.title),
          const SizedBox(height: AppSpacing.xs),
          InkWell(
            onTap: () =>
                context.push('/marketplace/stores/${promo.businessId}'),
            child: Text(
              promo.businessName,
              style: AppTextStyles.body.copyWith(color: AppColors.primary),
            ),
          ),
          if (promo.description?.isNotEmpty == true) ...[
            const SizedBox(height: AppSpacing.md),
            Text(promo.description!, style: AppTextStyles.bodyMuted),
          ],
          if (promo.conditions?.isNotEmpty == true) ...[
            const SizedBox(height: AppSpacing.md),
            Text('Condiciones', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.xs),
            Text(promo.conditions!, style: AppTextStyles.bodyMuted),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (price != null)
            Text(
              DisplayFormatters.formatMoney(price, currency: promo.currency),
              style: AppTextStyles.title.copyWith(color: AppColors.primary),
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
                        MarketplacePromoDetailSetQuantity(state.quantity - 1),
                      ),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('${state.quantity}', style: AppTextStyles.title),
              IconButton(
                onPressed: () => bloc.add(
                  MarketplacePromoDetailSetQuantity(state.quantity + 1),
                ),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              for (final method in const ['CIERVO', 'CONTACT', 'PENDING'])
                ChoiceChip(
                  label: Text(method),
                  selected: state.paymentMethod == method,
                  onSelected: (_) => bloc.add(
                    MarketplacePromoDetailSetPaymentMethod(method),
                  ),
                ),
            ],
          ),
          if (benefits != null) ...[
            const SizedBox(height: AppSpacing.md),
            Card(
              color: AppColors.surfaceHigh,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Beneficios', style: AppTextStyles.label),
                    const SizedBox(height: AppSpacing.xs),
                    _BenefitRow(
                      'Subtotal',
                      DisplayFormatters.formatMoney(
                        benefits.subtotal,
                        currency: benefits.currency,
                      ),
                    ),
                    _BenefitRow(
                      'Descuento',
                      DisplayFormatters.formatMoney(
                        benefits.discount,
                        currency: benefits.currency,
                      ),
                    ),
                    _BenefitRow(
                      'Cashback',
                      DisplayFormatters.formatMoney(
                        benefits.cashback,
                        currency: benefits.currency,
                      ),
                    ),
                    _BenefitRow('Puntos', '${benefits.totalPoints}'),
                    const Divider(),
                    _BenefitRow(
                      'Total a pagar',
                      DisplayFormatters.formatMoney(
                        benefits.totalPay,
                        currency: benefits.currency,
                      ),
                      emphasize: true,
                    ),
                    if (!benefits.eligible &&
                        benefits.eligibilityMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                          benefits.eligibilityMessage!,
                          style: AppTextStyles.bodyMuted.copyWith(
                            color: AppColors.warning,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          if (promo.reservationEnabled)
            CiervoButton(
              label: 'Reservar',
              icon: Icons.event_available_outlined,
              onPressed: onReserve,
            ),
          const SizedBox(height: AppSpacing.sm),
          CiervoButton(
            label: 'Comprar',
            icon: Icons.shopping_bag_outlined,
            onPressed: () => context.push(
              '/marketplace/promos/${promo.id}/checkout',
              extra: {
                'quantity': state.quantity,
                'paymentMethod': state.paymentMethod,
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow(this.label, this.value, {this.emphasize = false});

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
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
