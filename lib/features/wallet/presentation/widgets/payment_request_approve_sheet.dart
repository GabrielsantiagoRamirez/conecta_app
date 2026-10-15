import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../family_payments/domain/entities/family_payment_card.dart';
import '../../../family_payments/domain/repositories/family_payments_repository.dart';
import '../../../family_payments/presentation/bloc/payment_request_cards_bloc.dart';
import '../../domain/entities/payment_request.dart';
import '../../domain/entities/wallet_card.dart';

class PaymentRequestApproveOptions {
  const PaymentRequestApproveOptions({
    this.useBackupCard = false,
    this.familyPaymentCardId,
  });

  final bool useBackupCard;
  final String? familyPaymentCardId;
}

Future<PaymentRequestApproveOptions?> showPaymentRequestApproveSheet(
  BuildContext context, {
  required PaymentRequest request,
  required List<WalletCard> walletCards,
}) {
  final totalAvailable = walletCards.fold<double>(
    0,
    (sum, card) => sum + card.availableBalance,
  );
  final needsBackup = totalAvailable < request.amount;

  return showModalBottomSheet<PaymentRequestApproveOptions>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return BlocProvider(
        create: (_) =>
            PaymentRequestCardsBloc(getIt<FamilyPaymentsRepository>())
              ..add(const PaymentRequestCardsLoad()),
        child: _PaymentRequestApproveSheet(
          request: request,
          needsBackup: needsBackup,
        ),
      );
    },
  );
}

class _PaymentRequestApproveSheet extends StatefulWidget {
  const _PaymentRequestApproveSheet({
    required this.request,
    required this.needsBackup,
  });

  final PaymentRequest request;
  final bool needsBackup;

  @override
  State<_PaymentRequestApproveSheet> createState() =>
      _PaymentRequestApproveSheetState();
}

class _PaymentRequestApproveSheetState
    extends State<_PaymentRequestApproveSheet> {
  var _backupChosen = false;
  var useBackup = false;
  FamilyPaymentCard? selectedFamilyCard;

  FamilyPaymentCard? _preferredCard(List<FamilyPaymentCard> cards) {
    return selectedFamilyCard ??
        cards.where((card) => card.isBackup && card.isActive).firstOrNull ??
        cards.where((card) => card.isActive).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    return BlocBuilder<PaymentRequestCardsBloc, PaymentRequestCardsState>(
      builder: (context, state) {
        if (state.status != PaymentRequestCardsStatus.ready) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final familyCards = state.cards;
        final selected = _preferredCard(familyCards);
        final backup = _backupChosen
            ? useBackup
            : widget.needsBackup && familyCards.isNotEmpty;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Aprobar solicitud',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                DisplayFormatters.formatMoney(
                  request.amount,
                  currency: request.currency,
                ),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (request.description.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(request.description),
              ],
              const SizedBox(height: AppSpacing.md),
              if (widget.needsBackup) ...[
                Text(
                  'Tu saldo disponible no alcanza. Puedes usar tarjeta de respaldo familiar.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usar tarjeta de respaldo'),
                  value: backup,
                  onChanged: familyCards.isEmpty
                      ? null
                      : (value) => setState(() {
                          _backupChosen = true;
                          useBackup = value;
                        }),
                ),
              ],
              if (backup && familyCards.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: selected?.id,
                  decoration: const InputDecoration(
                    labelText: 'Tarjeta familiar',
                    prefixIcon: Icon(Icons.credit_card_outlined),
                  ),
                  items: familyCards
                      .map(
                        (card) => DropdownMenuItem(
                          value: card.id,
                          child: Text(
                            '${card.alias.isNotEmpty ? card.alias : card.brand} · ${card.maskedNumber}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() {
                    selectedFamilyCard = familyCards
                        .where((card) => card.id == value)
                        .firstOrNull;
                  }),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              FilledButton(
                onPressed: () {
                  if (widget.needsBackup && backup && selected == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Selecciona una tarjeta de respaldo.'),
                      ),
                    );
                    return;
                  }
                  Navigator.pop(
                    context,
                    PaymentRequestApproveOptions(
                      useBackupCard: backup,
                      familyPaymentCardId: backup ? selected?.id : null,
                    ),
                  );
                },
                child: const Text('Confirmar aprobación'),
              ),
            ],
          ),
        );
      },
    );
  }
}
