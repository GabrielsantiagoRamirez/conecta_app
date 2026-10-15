import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../family_payments/domain/entities/family_payment_record.dart';
import '../../../family_payments/presentation/pages/family_payment_navigation.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../kid_pay_for_me/presentation/pages/kid_pay_for_me_request_page.dart';
import '../bloc/kid_nfc_pay_bloc.dart';

class KidNfcPayPage extends StatelessWidget {
  const KidNfcPayPage({
    required this.businessId,
    required this.businessName,
    super.key,
  });

  final String businessId;
  final String businessName;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidNfcPayBloc(getIt<KidMeRepository>())
        ..add(KidNfcPayStarted(businessId: businessId)),
      child: _KidNfcPayView(businessName: businessName, businessId: businessId),
    );
  }
}

class _KidNfcPayView extends StatefulWidget {
  const _KidNfcPayView({required this.businessName, required this.businessId});

  final String businessName;
  final String businessId;

  @override
  State<_KidNfcPayView> createState() => _KidNfcPayViewState();
}

class _KidNfcPayViewState extends State<_KidNfcPayView> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _createSession() {
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un monto válido.')),
      );
      return;
    }
    context.read<KidNfcPayBloc>().add(KidNfcPayCreate(amount));
  }

  Future<void> _offerPayForMe() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Saldo insuficiente'),
        content: const Text(
          'No tienes saldo suficiente. ¿Quieres pedirle a tu familia?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Pedir a mi familia'),
          ),
        ],
      ),
    );
    if (go == true && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => KidPayForMeRequestPage(
            businessId: widget.businessId,
            businessName: widget.businessName,
          ),
        ),
      );
    }
    if (mounted) {
      context.read<KidNfcPayBloc>().add(const KidNfcPayClearInsufficient());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidNfcPayBloc, KidNfcPayState>(
      listenWhen: (previous, current) =>
          previous.offerPayForMe != current.offerPayForMe ||
          previous.status != current.status ||
          previous.paidMessage != current.paidMessage,
      listener: (context, state) async {
        if (state.offerPayForMe) {
          await _offerPayForMe();
          return;
        }
        if (state.status == KidNfcPayStatus.paid) {
          final detail = state.paymentDetail;
          if (detail is FamilyPaymentDetail) {
            showFamilyPaymentResultDialog(context, payment: detail);
          } else if (state.paidMessage != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.paidMessage!)));
          }
          if (context.mounted) Navigator.of(context).pop(true);
        } else if (state.status == KidNfcPayStatus.expired &&
            state.paidMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.paidMessage!)));
        }
      },
      builder: (context, state) {
        final creating = state.status == KidNfcPayStatus.creating;
        return Scaffold(
          appBar: AppBar(title: const Text('Pago NFC Kids')),
          body: ListView(
            padding: pagePaddingOf(context),
            children: [
              CiervoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.businessName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      'Acerca tu celular al terminal o muestra el código QR al comercio.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (state.session == null) ...[
                TextField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Monto (COP)',
                    prefixText: '\$ ',
                  ),
                ),
                if (state.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    state.errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                CiervoButton(
                  label: creating ? 'Preparando NFC...' : 'Activar pago NFC',
                  icon: Icons.nfc,
                  onPressed: creating ? null : _createSession,
                ),
              ] else ...[
                Center(
                  child: Column(
                    children: [
                      const Icon(Icons.nfc, size: 64),
                      const SizedBox(height: AppSpacing.md),
                      if (state.qrToken.isNotEmpty)
                        QrImageView(
                          data: state.qrToken,
                          size: 220,
                          backgroundColor: Colors.white,
                        )
                      else
                        const Text('Esperando token de sesión...'),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Estado: ${state.session?['status'] ?? 'Activa'}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
