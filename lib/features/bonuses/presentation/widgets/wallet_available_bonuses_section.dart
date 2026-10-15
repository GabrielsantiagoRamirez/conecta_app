import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/repositories/bonuses_repository.dart';
import '../bloc/bonuses_bloc.dart';
import '../pages/bonus_detail_page.dart';
import '../widgets/bonus_card.dart';

/// UI preparatoria para aplicar bonos disponibles en flujos de pago/wallet.
class WalletAvailableBonusesSection extends StatelessWidget {
  const WalletAvailableBonusesSection({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BonusesBloc(getIt<BonusesRepository>())
        ..add(const BonusesMineStarted(pageSize: 5, usableOnly: true)),
      child: const _WalletAvailableBonusesView(),
    );
  }
}

class _WalletAvailableBonusesView extends StatelessWidget {
  const _WalletAvailableBonusesView();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<BonusesBloc>().state;
    if (state.status != BonusesStatus.loaded || state.items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bonos disponibles para pagar',
          style: AppTextStyles.title.copyWith(color: AppColors.textPrimary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Selecciona un bono al confirmar tu pago cuando el comercio lo permita.',
          style: AppTextStyles.bodyMuted.copyWith(fontSize: 12),
        ),
        const SizedBox(height: AppSpacing.sm),
        ...state.items.map(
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
  }
}
