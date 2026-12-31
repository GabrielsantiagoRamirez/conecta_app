import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../bloc/wallet_nfc_visibility_bloc.dart';
import '../../../universal_nfc/presentation/pages/kids_nfc_parent_approvals_page.dart';
import '../../../universal_nfc/presentation/pages/payment_methods_page.dart';
import '../../../universal_nfc/presentation/pages/universal_nfc_pay_page.dart';
import '../../domain/entities/wallet_card.dart';
import '../pages/nfc_physical_cards_page.dart';
import '../utils/nfc_navigation.dart';

class WalletNfcSection extends StatelessWidget {
  const WalletNfcSection({this.selectedCard, super.key});

  final WalletCard? selectedCard;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => WalletNfcVisibilityBloc(getIt<ChatRepository>())
        ..add(const WalletNfcVisibilityStarted()),
      child: _WalletNfcSectionView(selectedCard: selectedCard),
    );
  }
}

class _WalletNfcSectionView extends StatelessWidget {
  const _WalletNfcSectionView({this.selectedCard});

  final WalletCard? selectedCard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? AppColors.primary : theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: BlocBuilder<WalletNfcVisibilityBloc, WalletNfcVisibilityState>(
        builder: (context, state) {
          final legacyNfc = state.legacyNfc;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ActionChip(
                avatar: Icon(
                  Icons.contactless_outlined,
                  size: 18,
                  color: accent,
                ),
                label: const Text('Tap Pay'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const UniversalNfcPayPage(),
                  ),
                ),
              ),
              ActionChip(
                avatar: Icon(
                  Icons.credit_score_outlined,
                  size: 18,
                  color: accent,
                ),
                label: const Text('Mis tarjetas'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PaymentMethodsPage(),
                  ),
                ),
              ),
              ActionChip(
                avatar: Icon(
                  Icons.family_restroom_outlined,
                  size: 18,
                  color: accent,
                ),
                label: const Text('Aprobaciones Kids'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const KidsNfcParentApprovalsPage(),
                  ),
                ),
              ),
              ActionChip(
                avatar: Icon(
                  Icons.credit_card_outlined,
                  size: 18,
                  color: accent,
                ),
                label: const Text('Tarjeta física'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        NfcPhysicalCardsPage(walletCard: selectedCard),
                  ),
                ),
              ),
              if (legacyNfc)
                ActionChip(
                  avatar: const Icon(Icons.nfc, size: 18),
                  label: const Text('Pago NFC Trans Conecta'),
                  onPressed: () => openNfcPaySetup(
                    context,
                    walletCardId: selectedCard?.id,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
