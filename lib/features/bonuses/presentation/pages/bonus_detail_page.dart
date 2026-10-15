import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/ciervo_share.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/ciervo_brand_loader.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../home/domain/entities/home_place.dart';
import '../../../media/presentation/authenticated_media_image.dart';
import '../../../place_detail/presentation/pages/place_detail_page.dart';
import '../../domain/entities/bonus.dart';
import '../../domain/repositories/bonuses_repository.dart';
import '../bloc/bonuses_bloc.dart';
import '../widgets/bonus_card.dart';

class BonusDetailPage extends StatelessWidget {
  const BonusDetailPage({required this.bonusId, super.key});

  final String bonusId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          BonusesBloc(getIt<BonusesRepository>())
            ..add(BonusesDetailStarted(bonusId)),
      child: _BonusDetailView(bonusId: bonusId),
    );
  }
}

class _BonusDetailView extends StatelessWidget {
  const _BonusDetailView({required this.bonusId});

  final String bonusId;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BonusesBloc, BonusesState>(
      listenWhen: (previous, current) =>
          previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final loading =
            state.status == BonusesStatus.initial ||
            state.status == BonusesStatus.loading;
        if (loading) {
          return const Scaffold(
            body: CiervoBrandLoader(message: 'Cargando bono'),
          );
        }
        final bonus = state.bonus;
        if (state.status == BonusesStatus.failure || bonus == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Bono')),
            body: Center(child: Text(state.errorMessage ?? 'No encontrado')),
          );
        }
        final canClaim = bonus.status == BonusStatus.active;
        final canRedeem =
            bonus.canRedeem ||
            bonus.status == BonusStatus.claimed ||
            bonus.status == BonusStatus.paid;
        return Scaffold(
          appBar: AppBar(title: const Text('Detalle del bono')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if ((bonus.imageUrl ?? '').isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: AuthenticatedMediaImage(
                      mediaId: bonus.imageUrl!,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              BonusCard(bonus: bonus, onTap: () {}),
              const SizedBox(height: AppSpacing.md),
              Text(bonus.description, style: AppTextStyles.body),
              if (bonus.validUntil != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Valido hasta: ${bonus.validUntil!.toLocal()}',
                  style: AppTextStyles.bodyMuted,
                ),
              ],
              if ((bonus.promoCode ?? '').isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  tileColor: AppColors.surfaceHigh,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  title: Text('Codigo: ${bonus.promoCode}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.share_outlined),
                        tooltip: 'Compartir codigo',
                        onPressed: () => CiervoShare.shareText(
                          'Codigo Ciervo Club: ${bonus.promoCode}',
                          subject: bonus.title,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_outlined),
                        tooltip: 'Copiar codigo',
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: bonus.promoCode!),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Codigo copiado.')),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              if (canClaim)
                CiervoButton(
                  label: state.busy ? 'Procesando...' : 'Reclamar bono',
                  icon: Icons.card_giftcard,
                  onPressed: state.busy
                      ? null
                      : () => context.read<BonusesBloc>().add(
                          BonusesClaim(bonusId),
                        ),
                ),
              if (!canClaim && canRedeem)
                CiervoButton(
                  label: state.busy ? 'Procesando...' : 'Redimir bono',
                  icon: Icons.redeem_outlined,
                  onPressed: state.busy
                      ? null
                      : () => context.read<BonusesBloc>().add(
                          BonusesRedeem(bonusId),
                        ),
                ),
              if (bonus.businessId.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PlaceDetailPage(
                        place: HomePlace(
                          id: bonus.businessId,
                          name: bonus.businessName,
                          category: 'Comercio',
                          rating: 0,
                          priceLevel: '',
                          distanceKm: bonus.distanceKm ?? 0,
                          matchPercent: 0,
                          imageUrl: bonus.imageUrl ?? '',
                          city: bonus.city,
                          countryCode: bonus.country,
                        ),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.storefront_outlined),
                  label: const Text('Ver establecimiento'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class PlaceDetailBonusesSection extends StatelessWidget {
  const PlaceDetailBonusesSection({required this.businessId, super.key});

  final String businessId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BonusesBloc(getIt<BonusesRepository>())
        ..add(
          BonusesCatalogStarted(
            BonusFilters(businessId: businessId, activeOnly: true, pageSize: 6),
          ),
        ),
      child: const _PlaceDetailBonusesBody(),
    );
  }
}

class _PlaceDetailBonusesBody extends StatelessWidget {
  const _PlaceDetailBonusesBody();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BonusesBloc, BonusesState>(
      builder: (context, state) {
        if (state.status == BonusesStatus.initial ||
            state.status == BonusesStatus.loading) {
          return const SizedBox(
            height: 48,
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
          );
        }
        final items = state.status == BonusesStatus.failure
            ? const <Bonus>[]
            : state.items;
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bonos activos',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            ...items.map(
              (bonus) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: BonusCard(
                  bonus: bonus,
                  compact: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BonusDetailPage(bonusId: bonus.id),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
