import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/kids/selected_kid_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/lookup/business_lookup_hit.dart';
import '../../../../shared/lookup/business_lookup_page.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../wallet/domain/entities/wallet_card.dart';
import '../../data/durable_pin_service.dart';
import '../../domain/entities/ciervo_pin.dart';
import '../../domain/repositories/pins_repository.dart';
import '../bloc/pins_bloc.dart';
import '../pages/pin_p2p_pay_page.dart';
import '../widgets/durable_pin_help_dialog.dart';
import '../widgets/pin_chat_share_sheet.dart';

class PinsPage extends StatelessWidget {
  const PinsPage({required this.card, super.key});

  final WalletCard card;

  @override
  Widget build(BuildContext context) {
    final currency = card.currency.trim().isEmpty
        ? 'COP'
        : card.currency.trim().toUpperCase();
    return BlocProvider(
      create: (_) => PinsBloc(
        getIt<PinsRepository>(),
        durable: getIt<DurablePinService>(),
        profile: getIt<ProfileRepository>(),
        kids: getIt<KidsRepository>(),
        selectedKid: getIt<SelectedKidContext>(),
      )..add(PinsLoadRequested(walletCardId: card.id, currency: currency)),
      child: _PinsView(card: card, currency: currency),
    );
  }
}

class _PinsView extends StatefulWidget {
  const _PinsView({required this.card, required this.currency});

  final WalletCard card;
  final String currency;

  @override
  State<_PinsView> createState() => _PinsViewState();
}

class _PinsViewState extends State<_PinsView> {
  bool _codeVisible = false;
  bool _helpChecked = false;

  Future<void> _load() {
    return context.read<PinsBloc>().run(
      PinsLoadRequested(
        walletCardId: widget.card.id,
        currency: widget.currency,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PinsBloc, PinsState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial ||
          previous.status != current.status,
      listener: (context, state) async {
        if (state.effect == PinsEffect.failed && state.errorMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
        if (state.effect == PinsEffect.cancelled) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('PIN cancelado.')));
        }
        if (!_helpChecked &&
            state.status == PinsStatus.ready &&
            state.durablePin != null) {
          _helpChecked = true;
          await maybeShowDurablePinHelpOnFirstView(context);
        }
      },
      builder: (context, state) {
        final durable = state.durablePin;
        final loading = state.status == PinsStatus.initial ||
            state.status == PinsStatus.loading;
        return Scaffold(
          appBar: AppBar(
            title: const Text('PIN Ciervo'),
            actions: [
              IconButton(
                tooltip: '¿Para qué sirve?',
                onPressed: () => showDurablePinHelpDialog(context),
                icon: const Icon(Icons.help_outline),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _load,
            child: loading
                ? ListView(
                    children: const [
                      SizedBox(height: AppSpacing.lg),
                      CiervoLoadingState(itemCount: 3),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      if (state.errorMessage != null &&
                          state.effect != PinsEffect.failed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Text(state.errorMessage!),
                        ),
                      CiervoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Tu PIN Ciervo',
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      showDurablePinHelpDialog(context),
                                  child: const Text('¿Para qué sirve?'),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Para comercios afiliados o cobros persona a persona. '
                              'Se renueva cada semana.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            if (durable == null)
                              const Text('No pudimos cargar tu PIN semanal.')
                            else ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _codeVisible ? durable.code : '••••••••',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(letterSpacing: 6),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: _codeVisible ? 'Ocultar' : 'Mostrar',
                                    onPressed: () => setState(
                                      () => _codeVisible = !_codeVisible,
                                    ),
                                    icon: Icon(
                                      _codeVisible
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Compartir en el chat',
                                    onPressed: () => showPinChatShareSheet(
                                      context,
                                      durable.code,
                                    ),
                                    icon: const Icon(Icons.chat_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Copiar',
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: durable.code),
                                      );
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('PIN copiado.'),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.copy_outlined),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'ID PIN: ${durable.paymentPinId ?? '—'}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                'Vigente hasta ${_formatExpiry(durable.expiresAt)}',
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            CiervoButton(
                              label: durable == null
                                  ? 'Obtener PIN'
                                  : 'Actualizar PIN',
                              icon: Icons.autorenew,
                              onPressed: state.rotating
                                  ? null
                                  : () => context.read<PinsBloc>().add(
                                      PinsRefreshDurableRequested(
                                        walletCardId: widget.card.id,
                                        currency: widget.currency,
                                        forceRefresh: true,
                                      ),
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            CiervoButton(
                              label: 'Cobrar a otra persona',
                              icon: Icons.person_outline,
                              variant: CiervoButtonVariant.secondary,
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<bool>(
                                  builder: (_) =>
                                      PinP2PPayPage(card: widget.card),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'PINs de comercio (puntual)',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _createPaymentPin,
                            icon: const Icon(Icons.add),
                            label: const Text('Crear'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (state.pins.isEmpty)
                        const CiervoCard(
                          child: Text('No tienes PINs de comercio activos.'),
                        )
                      else
                        ...state.pins.map(
                          (pin) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: CiervoCard(
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  '${pin.currency} ${pin.amount.toStringAsFixed(0)}',
                                ),
                                subtitle: Text(
                                  '${pin.displayStatus}'
                                  '${pin.expiresAt != null ? ' · vence ${pin.expiresAt}' : ''}',
                                ),
                                trailing: pin.canCancel
                                    ? IconButton(
                                        icon: const Icon(Icons.cancel_outlined),
                                        onPressed: () => context
                                            .read<PinsBloc>()
                                            .add(PinsCancelRequested(pin)),
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Future<void> _createPaymentPin() async {
    final picked = await Navigator.of(context).push<BusinessLookupHit>(
      MaterialPageRoute(
        builder: (_) => const BusinessLookupPage(
          title: 'PIN para un pago en comercio',
        ),
      ),
    );
    if (!mounted || picked == null) return;

    final amountController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('PIN para un pago en comercio'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Reserva saldo para un comercio concreto. Vence en 30 minutos.',
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              picked.name,
              style: Theme.of(dialogContext).textTheme.titleMedium,
            ),
            Text(
              picked.subtitle,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Monto (${widget.currency})',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              final amount = double.tryParse(
                amountController.text.replaceAll(',', '.'),
              );
              if (amount == null || amount <= 0) return;
              if (!widget.card.canSpend(amount)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Saldo disponible insuficiente '
                      '(${widget.currency} ${widget.card.availableBalance.toStringAsFixed(0)}).',
                    ),
                  ),
                );
                return;
              }
              Navigator.of(dialogContext).pop();
              final pin = await context.read<PinsBloc>().runFor<CiervoPin?>(
                PinsCreatePaymentRequested(
                  walletCardId: widget.card.id,
                  businessId: picked.id,
                  amount: amount,
                  currency: widget.currency,
                ),
              );
              if (!mounted || pin == null || (pin.pin ?? '').isEmpty) return;
              await showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('PIN de pago en comercio'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        pin.pin!,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const Text(
                        'Guárdalo ahora. Este PIN puntual no se vuelve a mostrar.',
                      ),
                    ],
                  ),
                  actions: [
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Entendido'),
                    ),
                  ],
                ),
              );
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  String _formatExpiry(DateTime value) {
    final local = value.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d/$m/${local.year} $h:$min';
  }
}
