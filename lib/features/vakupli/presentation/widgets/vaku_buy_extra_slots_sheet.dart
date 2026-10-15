import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../domain/entities/vakupli_plan.dart';
import '../bloc/vakupli_bloc.dart';
import '../bloc/vakupli_state.dart';

Future<bool> showVakuBuyExtraSlotsSheet(
  BuildContext context, {
  required VakupliPlan plan,
}) {
  final bloc = context.read<VakupliBloc>();
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: _VakuBuyExtraSlotsSheet(plan: plan),
    ),
  ).then((value) => value ?? false);
}

class _VakuBuyExtraSlotsSheet extends StatefulWidget {
  const _VakuBuyExtraSlotsSheet({required this.plan});

  final VakupliPlan plan;

  @override
  State<_VakuBuyExtraSlotsSheet> createState() =>
      _VakuBuyExtraSlotsSheetState();
}

class _VakuBuyExtraSlotsSheetState extends State<_VakuBuyExtraSlotsSheet> {
  int _packs = 1;
  String? _idempotencyKey;

  VakupliPlan get _plan => widget.plan;

  int get _guestsPerPack =>
      _plan.extraSlotPackSize > 0 ? _plan.extraSlotPackSize : 4;

  double get _unitPrice =>
      _plan.nextPackPriceUsd ??
      (((_plan.planCode ?? 'free').toLowerCase() == 'free') ? 2 : 1);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocConsumer<VakupliBloc, VakupliState>(
      listenWhen: (previous, current) =>
          current.noticeToken != previous.noticeToken &&
          (current.notice == VakupliNotice.extraSlotsPurchased ||
              current.notice == VakupliNotice.extraSlotsFailed),
      listener: (context, state) {
        if (state.notice == VakupliNotice.extraSlotsPurchased) {
          Navigator.of(context).pop(true);
          return;
        }
        setState(() => _idempotencyKey = null);
        final message = state.noticeMessage;
        if (message == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      },
      builder: (context, state) {
        final submitting = state.purchasingSlots;
        final totalUsd = _unitPrice * _packs;
        final guests = _guestsPerPack * _packs;
        final priceLabel = totalUsd == totalUsd.roundToDouble()
            ? totalUsd.toStringAsFixed(0)
            : totalUsd.toStringAsFixed(2);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Más cupos Vaku', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Cada pack suma +$_guestsPerPack invitados por 2 meses '
                '(cobro bimensual desde tu wallet).',
                style: theme.textTheme.bodyMedium,
              ),
              if (_plan.nextPackPriceLabel.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _plan.nextPackPriceLabel,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  const Text('Packs'),
                  const Spacer(),
                  IconButton(
                    onPressed: submitting || _packs <= 1
                        ? null
                        : () => setState(() => _packs -= 1),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('$_packs', style: theme.textTheme.titleMedium),
                  IconButton(
                    onPressed: submitting || _packs >= 20
                        ? null
                        : () => setState(() => _packs += 1),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              Text(
                '+$guests invitados · US\$$priceLabel',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              CiervoButton(
                label: submitting ? 'Comprando...' : 'Comprar con wallet',
                icon: Icons.shopping_bag_outlined,
                onPressed: submitting ? null : _purchase,
              ),
            ],
          ),
        );
      },
    );
  }

  void _purchase() {
    final groupId = _plan.id;
    if (groupId == null) return;
    final key = _idempotencyKey ??= IdempotencyKey.generate();
    context.read<VakupliBloc>().add(
      VakupliPurchaseExtraSlots(
        groupId: groupId,
        packs: _packs,
        idempotencyKey: key,
      ),
    );
  }
}
