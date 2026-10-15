// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../family_payments/data/dtos/family_payment_dtos.dart';
import '../../../family_payments/presentation/pages/family_payment_navigation.dart';
import '../../../receipts/domain/entities/action_confirmation.dart';
import '../../../receipts/presentation/pages/action_confirmation_page.dart';
import '../../domain/repositories/kids_repository.dart';
import '../bloc/child_business_payment_bloc.dart';

class ChildBusinessPaymentPage extends StatelessWidget {
  const ChildBusinessPaymentPage({required this.childId, super.key});

  final String childId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ChildBusinessPaymentBloc(
        getIt<KidsRepository>(),
        childId: childId,
      )..add(ChildBusinessPaymentStarted()),
      child: const _ChildBusinessPaymentView(),
    );
  }
}

class _ChildBusinessPaymentView extends StatefulWidget {
  const _ChildBusinessPaymentView();

  @override
  State<_ChildBusinessPaymentView> createState() =>
      _ChildBusinessPaymentViewState();
}

class _ChildBusinessPaymentViewState extends State<_ChildBusinessPaymentView> {
  final _amountController = TextEditingController();
  String? _selectedBusinessId;
  String? _selectedCardId;
  int _seenEffectId = 0;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  String _businessId(Map<String, dynamic> item) =>
      (item['businessId'] ?? item['id'] ?? '').toString();

  String _businessName(Map<String, dynamic> item) =>
      (item['name'] ?? item['displayName'] ?? 'Comercio').toString();

  String? _primaryCardId(List<Map<String, dynamic>> cards) {
    for (final card in cards) {
      if (card['isPrimary'] == true || card['primary'] == true) {
        return (card['id'] ?? card['cardId']).toString();
      }
    }
    if (cards.isEmpty) return null;
    return (cards.first['id'] ?? cards.first['cardId']).toString();
  }

  String? _resolveBusinessId(ChildBusinessPaymentState state) =>
      _selectedBusinessId ??
      (state.businesses.isNotEmpty
          ? _businessId(state.businesses.first)
          : null);

  String? _resolveCardId(ChildBusinessPaymentState state) =>
      _selectedCardId ?? _primaryCardId(state.cards);

  Map<String, dynamic>? _selectedCard(
    ChildBusinessPaymentState state,
    String? cardId,
  ) {
    if (cardId == null) return null;
    for (final card in state.cards) {
      if ('${card['id'] ?? card['cardId']}' == cardId) return card;
    }
    return null;
  }

  double _availableBalance(ChildBusinessPaymentState state, String? cardId) {
    final card = _selectedCard(state, cardId);
    if (card != null) {
      return _num(card['availableBalance'] ?? card['balance']);
    }
    return _num(state.wallet?['availableBalance'] ?? state.wallet?['balance']);
  }

  String? _validatePayment(
    ChildBusinessPaymentState state,
    double amount,
    String? businessId,
    String? cardId,
  ) {
    if (businessId == null || businessId.isEmpty) {
      return 'Selecciona un comercio permitido.';
    }
    if (amount <= 0) return 'Ingresa un monto valido.';
    if (state.businesses.every((item) => _businessId(item) != businessId)) {
      return 'Este comercio no esta permitido para el menor.';
    }
    final available = _availableBalance(state, cardId);
    if (available < amount) {
      return 'Saldo disponible insuficiente (COP ${available.toStringAsFixed(0)}).';
    }
    final daily = _num(state.limits?['dailyLimit'] ?? state.limits?['daily']);
    final weekly = _num(
      state.limits?['weeklyLimit'] ?? state.limits?['weekly'],
    );
    final monthly = _num(
      state.limits?['monthlyLimit'] ?? state.limits?['monthly'],
    );
    if (daily > 0 && amount > daily) {
      return 'Supera el limite diario (COP ${daily.toStringAsFixed(0)}).';
    }
    if (weekly > 0 && amount > weekly) {
      return 'Supera el limite semanal (COP ${weekly.toStringAsFixed(0)}).';
    }
    if (monthly > 0 && amount > monthly) {
      return 'Supera el limite mensual (COP ${monthly.toStringAsFixed(0)}).';
    }
    return null;
  }

  Future<void> _pay(ChildBusinessPaymentState state) async {
    final businessId = _resolveBusinessId(state);
    final cardId = _resolveCardId(state);
    final amount = double.tryParse(
      _amountController.text.trim().replaceAll(',', '.'),
    );
    if (amount == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Ingresa un monto valido.')));
      return;
    }
    final validation = _validatePayment(state, amount, businessId, cardId);
    if (validation != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(validation)));
      return;
    }

    final business = state.businesses.firstWhere(
      (item) => _businessId(item) == businessId,
    );
    final businessName = _businessName(business);
    final childName = state.child?.fullName ?? 'Menor';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar pago'),
        content: Text(
          'Pagar COP ${amount.toStringAsFixed(0)} en $businessName con la wallet de $childName?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar pago'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    context.read<ChildBusinessPaymentBloc>().add(
      ChildBusinessPaymentPay(
        businessId: businessId!,
        amount: amount,
        walletCardId: cardId,
        businessName: businessName,
        childName: childName,
      ),
    );
  }

  Future<void> _presentPayment(
    Map<String, dynamic> payload, {
    required String businessName,
    required String childName,
    required double amount,
  }) async {
    final detail = FamilyPaymentRecordDto.fromJson(payload).toDetailDomain();
    if (detail.usedParentCard) {
      await showFamilyPaymentResultDialog(context, payment: detail);
      return;
    }
    final confirmation = ActionConfirmation.fromJson(
      payload,
      fallbackTitle: 'Pago Kids confirmado',
      fallbackCode:
          payload['paymentId']?.toString() ??
          payload['transactionId']?.toString() ??
          payload['id']?.toString(),
    );
    final userCode =
        confirmation.userCiervoCode ?? await resolveCurrentCiervoUserCode();
    if (!mounted) return;
    await showCiervoPaymentReceipt(
      context,
      confirmation: ActionConfirmation(
        title: confirmation.title,
        confirmationCode: confirmation.confirmationCode,
        userCiervoCode: userCode,
        businessName: confirmation.businessName ?? businessName,
        amount: confirmation.amount ?? amount,
        currency: confirmation.currency ?? 'COP',
        status: confirmation.status ?? 'Completado',
        publicReceiptUrl:
            confirmation.publicReceiptUrl ??
            payload['receiptUrl']?.toString() ??
            payload['publicReceiptUrl']?.toString(),
        shareDescription: 'Pago realizado con la wallet Kids de $childName.',
      ),
      referenceLabel: 'Comercio',
      referenceValue: businessName,
    );
  }

  void _reload() {
    context.read<ChildBusinessPaymentBloc>().add(ChildBusinessPaymentStarted());
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChildBusinessPaymentBloc, ChildBusinessPaymentState>(
      listenWhen: (previous, current) =>
          previous.effectId != current.effectId ||
          previous.status != current.status,
      listener: (context, state) async {
        if (_selectedBusinessId == null && state.businesses.isNotEmpty) {
          setState(
            () => _selectedBusinessId = _businessId(state.businesses.first),
          );
        }
        if (_selectedCardId == null) {
          final cardId = _primaryCardId(state.cards);
          if (cardId != null) setState(() => _selectedCardId = cardId);
        }
        if (state.effectId == _seenEffectId) return;
        _seenEffectId = state.effectId;
        final payload = state.paymentPayload;
        if (payload != null) {
          await _presentPayment(
            payload,
            businessName: state.paymentBusinessName ?? 'Comercio',
            childName: state.paymentChildName ?? 'Menor',
            amount: state.paymentAmount ?? 0,
          );
          if (!context.mounted) return;
          context.read<ChildBusinessPaymentBloc>().add(
            ChildBusinessPaymentStarted(),
          );
          return;
        }
        final message = state.actionMessage;
        if (message != null && message.isNotEmpty) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        final paying = state.status == ChildBusinessPaymentStatus.paying;
        final loading =
            state.status == ChildBusinessPaymentStatus.initial ||
            state.status == ChildBusinessPaymentStatus.loading;
        final businessId = _resolveBusinessId(state);
        final cardId = _resolveCardId(state);
        final available = _availableBalance(state, cardId);
        return Scaffold(
          appBar: AppBar(title: const Text('Pago en comercio')),
          body: RefreshIndicator(
            onRefresh: () => context.read<ChildBusinessPaymentBloc>().run(
              ChildBusinessPaymentStarted(),
            ),
            child: loading
                ? ListView(
                    padding: pagePaddingOf(context),
                    children: const [CiervoLoadingState(itemCount: 4)],
                  )
                : state.errorMessage != null && state.child == null
                ? ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      CiervoErrorState(
                        title: 'No pudimos cargar el pago',
                        description: state.errorMessage!,
                        onRetry: _reload,
                      ),
                    ],
                  )
                : ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: maxContentWidthOf(context),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CiervoCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      state.child?.fullName ?? 'Menor',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      'Saldo disponible: COP ${available.toStringAsFixed(0)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(color: AppColors.primary),
                                    ),
                                    if (_num(state.wallet?['heldBalance']) > 0)
                                      Text(
                                        'Retenido: COP ${_num(state.wallet?['heldBalance']).toStringAsFixed(0)}',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              if (state.limits != null &&
                                  (_num(state.limits?['dailyLimit']) > 0 ||
                                      _num(state.limits?['weeklyLimit']) > 0 ||
                                      _num(state.limits?['monthlyLimit']) > 0))
                                CiervoCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Límites de gasto',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      if (_num(state.limits?['dailyLimit']) > 0)
                                        Text(
                                          'Diario: COP ${_num(state.limits?['dailyLimit']).toStringAsFixed(0)}',
                                        ),
                                      if (_num(state.limits?['weeklyLimit']) >
                                          0)
                                        Text(
                                          'Semanal: COP ${_num(state.limits?['weeklyLimit']).toStringAsFixed(0)}',
                                        ),
                                      if (_num(state.limits?['monthlyLimit']) >
                                          0)
                                        Text(
                                          'Mensual: COP ${_num(state.limits?['monthlyLimit']).toStringAsFixed(0)}',
                                        ),
                                    ],
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.md),
                              if (state.businesses.isEmpty)
                                const CiervoEmptyState(
                                  title: 'Sin comercios permitidos',
                                  description:
                                      'Configura comercios permitidos antes de pagar.',
                                  icon: Icons.storefront_outlined,
                                )
                              else ...[
                                CiervoCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        'Comercio permitido',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: AppSpacing.sm),
                                      DropdownButtonFormField<String>(
                                        value: businessId,
                                        decoration: const InputDecoration(
                                          prefixIcon: Icon(
                                            Icons.store_outlined,
                                          ),
                                          hintText: 'Selecciona comercio',
                                        ),
                                        items: state.businesses
                                            .map(
                                              (item) => DropdownMenuItem(
                                                value: _businessId(item),
                                                child: Text(
                                                  _businessName(item),
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: paying
                                            ? null
                                            : (value) => setState(
                                                () =>
                                                    _selectedBusinessId = value,
                                              ),
                                      ),
                                      if (state.cards.length > 1) ...[
                                        const SizedBox(height: AppSpacing.md),
                                        Text(
                                          'Tarjeta Kids',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                        ),
                                        const SizedBox(height: AppSpacing.sm),
                                        DropdownButtonFormField<String>(
                                          value: cardId,
                                          decoration: const InputDecoration(
                                            prefixIcon: Icon(
                                              Icons.credit_card_outlined,
                                            ),
                                          ),
                                          items: state.cards
                                              .map(
                                                (card) => DropdownMenuItem(
                                                  value:
                                                      '${card['id'] ?? card['cardId']}',
                                                  child: Text(
                                                    '${card['displayName'] ?? 'Tarjeta Kids'} · COP ${_num(card['availableBalance'] ?? card['balance']).toStringAsFixed(0)}',
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: paying
                                              ? null
                                              : (value) => setState(
                                                  () => _selectedCardId = value,
                                                ),
                                        ),
                                      ],
                                      const SizedBox(height: AppSpacing.md),
                                      TextField(
                                        controller: _amountController,
                                        enabled: !paying,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Monto (COP)',
                                          prefixIcon: Icon(
                                            Icons.payments_outlined,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.lg),
                                      CiervoButton(
                                        label: paying
                                            ? 'Procesando pago'
                                            : 'Pagar en comercio',
                                        icon: Icons.point_of_sale_outlined,
                                        state: paying
                                            ? CiervoButtonState.loading
                                            : CiervoButtonState.normal,
                                        onPressed: paying
                                            ? null
                                            : () => _pay(state),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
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

  double _num(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
}
