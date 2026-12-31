// ignore_for_file: curly_braces_in_flow_control_structures, unused_import

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../financial_history/presentation/pages/financial_history_page.dart';
import '../../../notifications/domain/entities/notification_badges.dart';
import '../../../notifications/presentation/bloc/notification_badges_bloc.dart';
import '../../../notifications/presentation/pages/notifications_page.dart';
import '../../../qr_hub/presentation/pages/qr_hub_page.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../profile/presentation/bloc/profile_snapshot_bloc.dart';
import '../../../../shared/widgets/ciervo_user_id_badge.dart';
import '../../../../shared/widgets/ciervo_logo_mark.dart';
import '../../domain/entities/wallet_card.dart';
import '../../domain/entities/wallet_transaction.dart';
import '../bloc/wallet_bloc.dart';
import '../bloc/wallet_event.dart';
import '../cubit/wallet_state.dart';
import '../utils/nfc_navigation.dart';
import 'ciervo_digital_card.dart';
import 'exchange_rate_banner.dart';
import '../../../bonuses/presentation/widgets/wallet_available_bonuses_section.dart';
import '../../../secure_shipment/presentation/pages/secure_shipment_list_page.dart';
import '../pages/recharge_page.dart';
import '../pages/transfer_page.dart';

class PremiumWalletDashboard extends StatefulWidget {
  const PremiumWalletDashboard({required this.state, super.key});

  final WalletState state;

  @override
  State<PremiumWalletDashboard> createState() => _PremiumWalletDashboardState();
}

class _PremiumWalletDashboardState extends State<PremiumWalletDashboard> {
  String? _displayAlias;

  WalletCard? get _card =>
      widget.state.selectedCard ??
      widget.state.cards.where((c) => c.isPrimary).firstOrNull ??
      widget.state.cards.firstOrNull;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ProfileSnapshotBloc(getIt<ProfileRepository>())
            ..add(const ProfileSnapshotLoad()),
      child: BlocBuilder<ProfileSnapshotBloc, ProfileSnapshotState>(
        builder: (context, profileState) =>
            _dashboard(context, profileState.displayFirstName),
      ),
    );
  }

  Widget _dashboard(BuildContext context, String userName) {
    final palette = CiervoWalletPalette.of(context);
    final card = _card;
    final balance = card?.availableBalance ?? 0;
    final currency = card?.currency ?? 'COP';
    final recent = widget.state.transactions.take(3).toList();

    return ColoredBox(
      color: palette.background,
      child: SafeArea(
        child: RefreshIndicator(
          color: CiervoBrandColors.gold,
          onRefresh: () {
            final bloc = context.read<WalletBloc>();
            final done = bloc.stream.firstWhere(
              (next) =>
                  next.status == WalletStatus.loaded ||
                  next.status == WalletStatus.empty ||
                  next.status == WalletStatus.failure,
            );
            bloc.add(const WalletLoad());
            return done;
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              _Header(userName: userName, palette: palette),
              if (widget.state.ciervoUserCode != null) ...[
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.lg),
              if (card != null)
                CiervoDigitalCard(
                  holderName: userName,
                  alias: _displayAlias ?? card.name,
                  status: card.status,
                  mask: card.mask ?? 'Tarjeta digital Trans Conecta',
                  isBlocked: card.isBlocked,
                  onCustomizeAlias: () => _editAlias(context, card),
                  onNfcTap: () =>
                      openNfcPaySetup(context, walletCardId: card.id),
                ),
              const SizedBox(height: AppSpacing.lg),
              const SizedBox(height: AppSpacing.sm),
              _BalanceBar(
                balance: balance,
                currency: currency,
                palette: palette,
                onRecharge: card == null
                    ? null
                    : () async {
                        await Navigator.of(context).push<bool>(
                          MaterialPageRoute<bool>(
                            builder: (_) => RechargePage(card: card),
                          ),
                        );
                        if (context.mounted) {
                          context.read<WalletBloc>().add(const WalletLoad());
                        }
                      },
              ),
              const ExchangeRateBanner(),
              const SizedBox(height: AppSpacing.xl),
              _QuickActionsRow(
                card: card,
                palette: palette,
                onBlock: card == null
                    ? null
                    : () => _confirmBlockCard(context, card),
              ),
              const SizedBox(height: AppSpacing.md),
              _SecureShipmentEntry(palette: palette),
              const SizedBox(height: AppSpacing.xl),
              const WalletAvailableBonusesSection(),
              const SizedBox(height: AppSpacing.xl),
              _RecentMovementsHeader(
                palette: palette,
                onSeeAll: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const FinancialHistoryPage(),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (recent.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Text(
                    'Aún no hay movimientos recientes.',
                    style: TextStyle(color: palette.textMuted),
                  ),
                )
              else
                ...recent.map(
                  (tx) => _MovementTile(transaction: tx, palette: palette),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editAlias(BuildContext context, WalletCard card) async {
    final palette = CiervoWalletPalette.of(context);
    final controller = TextEditingController(text: _displayAlias ?? card.name);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.surface,
        title: const Text('Personalizar apodo'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Tu apodo en la tarjeta'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      setState(() => _displayAlias = controller.text.trim());
    }
  }

  Future<void> _confirmBlockCard(BuildContext context, WalletCard card) async {
    final cubit = context.read<WalletBloc>();
    final isBlocked = card.isBlocked;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isBlocked ? 'Desbloquear tarjeta' : 'Bloquear tarjeta'),
        content: Text(
          isBlocked
              ? '¿Quieres desbloquear "${card.name}"? Podrás volver a usarla para pagos y recargas.'
              : '¿Quieres bloquear "${card.name}"? No podrás usarla hasta desbloquearla.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isBlocked ? 'Desbloquear' : 'Bloquear'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      if (isBlocked) {
        cubit.add(WalletUnblock(card.id));
      } else {
        cubit.add(WalletBlock(card.id));
      }
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.userName, required this.palette});
  final String userName;
  final CiervoWalletPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: palette.textPrimary,
                  ),
                  children: [
                    const TextSpan(text: 'Hola, '),
                    TextSpan(
                      text: userName,
                      style: const TextStyle(color: CiervoBrandColors.gold),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Bienvenido a tu cuenta Trans Conecta',
                style: TextStyle(color: palette.textMuted),
              ),
            ],
          ),
        ),
        BlocBuilder<NotificationBadgesBloc, NotificationBadges>(
          builder: (context, badges) {
            final count = badges.total;
            return IconButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const NotificationsPage(),
                ),
              ),
              icon: Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                child: const Icon(
                  Icons.notifications_outlined,
                  color: CiervoBrandColors.gold,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _BalanceBar extends StatelessWidget {
  const _BalanceBar({
    required this.balance,
    required this.currency,
    required this.palette,
    this.onRecharge,
  });

  final double balance;
  final String currency;
  final CiervoWalletPalette palette;
  final VoidCallback? onRecharge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.surfaceHigh,
        borderRadius: AppRadii.card,
        border: Theme.of(context).brightness == Brightness.light
            ? Border.all(color: palette.textMuted.withValues(alpha: 0.2))
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SALDO RECARGADO',
                  style: TextStyle(
                    color: CiervoBrandColors.goldSoft,
                    fontSize: 11,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatMoney(balance, currency),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 48,
            color: CiervoBrandColors.gold.withValues(alpha: 0.25),
          ),
          const SizedBox(width: AppSpacing.md),
          InkWell(
            onTap: onRecharge,
            borderRadius: AppRadii.card,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    color: onRecharge == null
                        ? palette.textMuted
                        : CiervoBrandColors.gold,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'RECARGAR\nSALDO',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: onRecharge == null
                          ? palette.textMuted
                          : CiervoBrandColors.goldSoft,
                      fontSize: 9,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    required this.card,
    required this.palette,
    this.onBlock,
  });

  final WalletCard? card;
  final CiervoWalletPalette palette;
  final VoidCallback? onBlock;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _CircleAction(
          label: 'Estado de cuenta',
          icon: Icons.credit_card_outlined,
          palette: palette,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const FinancialHistoryPage(),
            ),
          ),
        ),
        _CircleAction(
          label: 'Escanear QR',
          useCiervoLogo: true,
          palette: palette,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const ScanQrPage())),
        ),
        _CircleAction(
          label: 'Transferir',
          icon: Icons.swap_horiz,
          palette: palette,
          onTap: card == null
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TransferPage(card: card),
                  ),
                ),
        ),
        _CircleAction(
          label: card?.isBlocked == true ? 'Desbloquear' : 'Bloquear tarjeta',
          icon: card?.isBlocked == true
              ? Icons.lock_open_outlined
              : Icons.lock_outline,
          palette: palette,
          onTap: onBlock,
        ),
      ],
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.label,
    required this.palette,
    this.icon,
    this.useCiervoLogo = false,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool useCiervoLogo;
  final CiervoWalletPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(40),
      child: Column(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: palette.surfaceHigh,
            child: useCiervoLogo
                ? Opacity(
                    opacity: onTap == null ? 0.45 : 1,
                    child: const CiervoLogoMark(size: 30),
                  )
                : Icon(
                    icon ?? Icons.apps,
                    color: onTap == null
                        ? palette.textMuted
                        : CiervoBrandColors.gold,
                  ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 86,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: label.length > 11 ? 10 : 11,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentMovementsHeader extends StatelessWidget {
  const _RecentMovementsHeader({required this.palette, required this.onSeeAll});
  final CiervoWalletPalette palette;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Movimientos recientes',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TextButton(
          onPressed: onSeeAll,
          child: const Text(
            'Ver todos >',
            style: TextStyle(color: CiervoBrandColors.gold),
          ),
        ),
      ],
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.transaction, required this.palette});
  final WalletTransaction transaction;
  final CiervoWalletPalette palette;

  @override
  Widget build(BuildContext context) {
    final isCredit =
        transaction.direction.toLowerCase().contains('in') ||
        transaction.direction.toLowerCase().contains('credit') ||
        transaction.amount > 0 &&
            transaction.type.toLowerCase().contains('recharge');
    final color = isCredit
        ? CiervoBrandColors.income
        : CiervoBrandColors.expense;
    final prefix = isCredit ? '+' : '-';
    final date = transaction.createdAt?.toLocal();
    final dateLabel = date == null
        ? ''
        : '${date.day.toString().padLeft(2, '0')} ${_month(date.month)} ${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.card,
        border: Theme.of(context).brightness == Brightness.light
            ? Border.all(color: palette.textMuted.withValues(alpha: 0.15))
            : null,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: palette.surfaceHigh,
            child: Icon(
              _iconFor(transaction),
              color: CiervoBrandColors.gold,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.description.isEmpty
                      ? transaction.type
                      : transaction.description,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (dateLabel.isNotEmpty)
                  Text(
                    dateLabel,
                    style: TextStyle(color: palette.textMuted, fontSize: 12),
                  ),
              ],
            ),
          ),
          Text(
            '$prefix${_formatMoney(transaction.amount.abs(), transaction.currency)}',
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, color: palette.textMuted, size: 18),
        ],
      ),
    );
  }

  IconData _iconFor(WalletTransaction tx) {
    final text = '${tx.type} ${tx.description}'.toLowerCase();
    if (text.contains('recarga')) return Icons.add_circle_outline;
    if (text.contains('cafe') || text.contains('restaur'))
      return Icons.local_cafe_outlined;
    if (text.contains('compra') || text.contains('tienda'))
      return Icons.shopping_bag_outlined;
    return Icons.receipt_long_outlined;
  }

  String _month(int m) {
    const months = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    return months[m - 1];
  }
}

class _SecureShipmentEntry extends StatelessWidget {
  const _SecureShipmentEntry({required this.palette});

  final CiervoWalletPalette palette;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surface,
      borderRadius: AppRadii.card,
      child: InkWell(
        borderRadius: AppRadii.card,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SecureShipmentListPage()),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: CiervoBrandColors.gold.withValues(alpha: 0.15),
                  borderRadius: AppRadii.card,
                ),
                child: const Icon(
                  Icons.local_shipping_outlined,
                  color: CiervoBrandColors.gold,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Envíos seguros',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'PIN dual, fondos en custodia y recibo al liberar pago',
                      style: TextStyle(color: palette.textMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: palette.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatMoney(double amount, String currency) {
  final symbol = currency == 'COP' ? '\$' : '$currency ';
  return '$symbol${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
}
