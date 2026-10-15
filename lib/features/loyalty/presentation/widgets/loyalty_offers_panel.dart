import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../data/loyalty_repository.dart';
import '../../domain/loyalty_commerce.dart';
import '../bloc/loyalty_offers_bloc.dart';

class LoyaltyOffersPanel extends StatelessWidget {
  const LoyaltyOffersPanel({required this.businessId, super.key});

  final int businessId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoyaltyOffersBloc(getIt<LoyaltyRepository>())
        ..add(
          LoyaltyOffersStarted(country: _country(), businessId: businessId),
        ),
      child: const _OffersBody(),
    );
  }
}

class _OffersBody extends StatefulWidget {
  const _OffersBody();

  @override
  State<_OffersBody> createState() => _OffersBodyState();
}

class _OffersBodyState extends State<_OffersBody> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<LoyaltyOffersBloc>().add(const LoyaltyOffersForeground());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LoyaltyOffersBloc, LoyaltyOffersState>(
      listenWhen: (previous, current) =>
          previous.quoteNonce != current.quoteNonce,
      listener: (context, state) {
        final message = state.quoteMessage;
        if (message == null || message.isEmpty) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      },
      builder: (context, state) {
        if (state.loading && state.offers.isEmpty) return const SizedBox.shrink();
        if (state.offers.isEmpty && state.paymentMethods.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ofertas', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            if (state.errorMessage != null) Text(state.errorMessage!),
            if (state.paymentMethods.isNotEmpty)
              Text('Acepta: ${state.paymentMethods.join(', ')}'),
            for (final offer in state.offers) ...[
              const SizedBox(height: AppSpacing.sm),
              CiervoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(offer.title)),
                        if (offer.isScheduled)
                          const Chip(label: Text('Próximamente')),
                      ],
                    ),
                    if (offer.benefitLabel.isNotEmpty) Text(offer.benefitLabel),
                    if (offer.paymentConditionLabel.isNotEmpty)
                      Text(offer.paymentConditionLabel),
                    if (offer.scheduleLabel.isNotEmpty) Text(offer.scheduleLabel),
                    if (offer.branchLabel.isNotEmpty) Text(offer.branchLabel),
                    if (offer.restrictions.isNotEmpty) Text(offer.restrictions),
                    TextButton(
                      onPressed: () => _quote(context, offer),
                      child: const Text('¿Cuánto gano?'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _quote(BuildContext context, LoyaltyOffer offer) async {
    loyaltyOfferContext.remember(offer);
    final amount = TextEditingController();
    final method = TextEditingController(
      text: offer.paymentMethodCodes.isEmpty ? '' : offer.paymentMethodCodes.first,
    );
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Cuánto gano?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Monto'),
            ),
            TextField(
              controller: method,
              decoration: const InputDecoration(labelText: 'Medio de pago'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Calcular'),
          ),
        ],
      ),
    );
    final value = num.tryParse(amount.text.replaceAll(',', '.'));
    final code = method.text.trim();
    amount.dispose();
    method.dispose();
    if (accepted != true || value == null || code.isEmpty || !context.mounted) {
      return;
    }
    context.read<LoyaltyOffersBloc>().add(
      LoyaltyOffersQuote(
        businessId: offer.businessId,
        paymentMethodCode: code,
        amount: value,
        name: offer.title,
      ),
    );
  }
}

String _country() {
  final code = WidgetsBinding
      .instance
      .platformDispatcher
      .locale
      .countryCode
      ?.toUpperCase();
  return code == 'CL' ? 'CL' : 'CO';
}
