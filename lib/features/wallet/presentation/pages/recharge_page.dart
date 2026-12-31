import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_brand_loader.dart';
import '../../domain/entities/wallet_card.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../bloc/wallet_bloc.dart';
import '../bloc/wallet_event.dart';
import '../cubit/wallet_state.dart';
import '../../../receipts/domain/entities/action_confirmation.dart';
import '../../../receipts/presentation/pages/action_confirmation_page.dart';

class RechargePage extends StatefulWidget {
  const RechargePage({required this.card, super.key});
  final WalletCard card;

  @override
  State<RechargePage> createState() => _RechargePageState();
}

class _RechargePageState extends State<RechargePage>
    with WidgetsBindingObserver {
  final _amountController = TextEditingController();
  late final WalletBloc _walletBloc;
  late final WalletRepository _walletRepository;
  String? _lastIntentId;
  bool _pollingOnResume = false;
  bool _rechargeSucceeded = false;
  bool _wasInBackground = false;
  late String _displayCurrency;

  @override
  void initState() {
    super.initState();
    _walletRepository = getIt<WalletRepository>();
    _walletBloc = WalletBloc(_walletRepository);
    _displayCurrency = widget.card.currency.trim().isNotEmpty
        ? widget.card.currency.trim().toUpperCase()
        : '';
    WidgetsBinding.instance.addObserver(this);
    _resolveDisplayCurrency();
  }

  Future<void> _resolveDisplayCurrency() async {
    final resolved = await _walletRepository.resolveRechargeCurrency(
      widget.card.currency,
    );
    if (!mounted) return;
    setState(() => _displayCurrency = resolved);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _amountController.dispose();
    _walletBloc.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasInBackground = true;
      return;
    }
    if (state != AppLifecycleState.resumed || !_wasInBackground) return;
    _wasInBackground = false;
    final intentId = _lastIntentId;
    if (intentId == null || intentId.isEmpty || _pollingOnResume) return;
    _pollingOnResume = true;
    _walletBloc.add(WalletPollRechargeIntent(intentId));
    _walletBloc.stream
        .firstWhere(
          (state) =>
              state.rechargeIntent?.id == intentId ||
              state.errorMessage ==
                  'No se pudo confirmar el pago. Intenta de nuevo.',
        )
        .whenComplete(() {
          _pollingOnResume = false;
        });
  }

  Future<void> _onRechargeSucceeded(
    BuildContext context,
    WalletState state,
  ) async {
    if (_rechargeSucceeded) return;
    _rechargeSucceeded = true;
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;
    final userCode = await resolveCurrentCiervoUserCode();
    if (!context.mounted) return;
    await showCiervoPaymentReceipt(
      context,
      confirmation: ActionConfirmation(
        title: 'Recarga confirmada',
        confirmationCode: state.rechargeIntent?.id ?? _lastIntentId ?? '',
        userCiervoCode: userCode,
        amount: amount > 0 ? amount : null,
        currency: _displayCurrency,
        status: 'Pago realizado con éxito',
        shareDescription: 'Tu saldo Trans Conecta fue recargado correctamente.',
      ),
      referenceLabel: 'Tarjeta',
      referenceValue: widget.card.name,
      onDone: () {
        Navigator.of(context).pop();
        if (context.mounted) Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _walletBloc,
      child: BlocConsumer<WalletBloc, WalletState>(
        listenWhen: (previous, current) =>
            previous.rechargeIntent != current.rechargeIntent ||
            previous.errorMessage != current.errorMessage ||
            previous.successMessage != current.successMessage,
        buildWhen: (previous, current) =>
            previous.isLoading != current.isLoading ||
            previous.rechargeIntent?.id != current.rechargeIntent?.id ||
            previous.errorMessage != current.errorMessage,
        listener: (context, state) async {
          if (state.errorMessage != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
          }
          if (state.rechargeIntent?.isSucceeded == true &&
              state.successMessage != null &&
              state.successMessage!.contains('acreditada')) {
            await _onRechargeSucceeded(context, state);
            return;
          }
          if (state.successMessage != null &&
              state.successMessage!.contains('Recarga') &&
              state.rechargeIntent?.isSucceeded != true) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.successMessage!)));
          }
          final url = state.rechargeIntent?.checkoutUrl;
          final intentId = state.rechargeIntent?.id;
          if (url != null && url.isNotEmpty && intentId != _lastIntentId) {
            _lastIntentId = intentId;
            await launchUrl(
              Uri.parse(url),
              mode: LaunchMode.externalApplication,
            );
          }
        },
        builder: (context, state) {
          final intentId = state.rechargeIntent?.id ?? _lastIntentId;
          return Scaffold(
            appBar: AppBar(title: const Text('Recargar')),
            body: Stack(
              children: [
                AbsorbPointer(
                  absorbing: state.isLoading,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.card.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Disponible: $_displayCurrency ${widget.card.availableBalance.toStringAsFixed(0)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Tras pagar en Mercado Pago, vuelve a la app. '
                            'Consultamos el estado automaticamente o usa el boton de abajo.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          TextField(
                            controller: _amountController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              hintText: 'Monto a recargar',
                              prefixText: '$_displayCurrency ',
                              prefixIcon: const Icon(Icons.attach_money),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          CiervoButton(
                            label: state.isLoading
                                ? 'Creando recarga'
                                : 'Continuar a Mercado Pago',
                            icon: Icons.open_in_new,
                            state: state.isLoading
                                ? CiervoButtonState.loading
                                : CiervoButtonState.normal,
                            onPressed: () {
                              final parsed =
                                  double.tryParse(
                                    _amountController.text.replaceAll(',', '.'),
                                  ) ??
                                  0;
                              if (parsed <= 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Ingresa un monto valido.'),
                                  ),
                                );
                                return;
                              }
                              final amount =
                                  CountryRegistration.mercadoPagoCheckoutAmount(
                                    parsed,
                                    _displayCurrency,
                                  ).toDouble();
                              context.read<WalletBloc>().add(
                                WalletCreateRechargeIntent(
                                  widget.card.id,
                                  amount,
                                  currency: _displayCurrency,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          CiervoButton(
                            label: 'Ya pague, consultar estado',
                            variant: CiervoButtonVariant.secondary,
                            icon: Icons.refresh,
                            onPressed: intentId == null
                                ? null
                                : () => context
                                      .read<WalletBloc>()
                                      .add(WalletSyncRechargeIntent(intentId)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (state.isLoading)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.88),
                      ),
                      child: const CiervoBrandLoader(
                        message: 'Consultando recarga segura',
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
