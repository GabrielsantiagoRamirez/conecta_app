import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/ciervo_share.dart';
import '../../data/loyalty_repository.dart';
import '../bloc/loyalty_token_bloc.dart';

class LoyaltyTokenPage extends StatelessWidget {
  const LoyaltyTokenPage({
    required this.businessId,
    required this.businessName,
    required this.maxAmount,
    required this.purpose,
    super.key,
  });

  final int businessId;
  final String businessName;
  final num maxAmount;
  final String purpose;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoyaltyTokenBloc(getIt<LoyaltyRepository>()),
      child: _LoyaltyTokenView(
        businessId: businessId,
        businessName: businessName,
        maxAmount: maxAmount,
        purpose: purpose,
      ),
    );
  }
}

class _LoyaltyTokenView extends StatefulWidget {
  const _LoyaltyTokenView({
    required this.businessId,
    required this.businessName,
    required this.maxAmount,
    required this.purpose,
  });

  final int businessId;
  final String businessName;
  final num maxAmount;
  final String purpose;

  @override
  State<_LoyaltyTokenView> createState() => _LoyaltyTokenViewState();
}

class _LoyaltyTokenViewState extends State<_LoyaltyTokenView> {
  late final TextEditingController _amount;
  Timer? _ticker;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: widget.maxAmount == widget.maxAmount.roundToDouble()
          ? widget.maxAmount.toStringAsFixed(0)
          : widget.maxAmount.toString(),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _amount.dispose();
    super.dispose();
  }

  void _startCountdown(DateTime? expiresAt) {
    _ticker?.cancel();
    void tick() {
      final end = expiresAt ?? DateTime.now().add(const Duration(minutes: 5));
      final left = end.difference(DateTime.now());
      if (!mounted) return;
      setState(() => _left = left.isNegative ? Duration.zero : left);
    }

    tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  @override
  Widget build(BuildContext context) {
    final pooling = widget.purpose == 'pool';
    return Scaffold(
      appBar: AppBar(
        title: Text(pooling ? 'Aportar a un amigo' : 'Pagar con cashback'),
      ),
      body: BlocConsumer<LoyaltyTokenBloc, LoyaltyTokenState>(
        listenWhen: (previous, current) => previous.token != current.token,
        listener: (context, state) => _startCountdown(state.token?.expiresAt),
        builder: (context, state) {
          final token = state.token;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(widget.businessName),
              const SizedBox(height: AppSpacing.sm),
              Text(
                pooling
                    ? 'Este código se suma a la cuenta de quien paga en ${widget.businessName}. Compártelo una sola vez.'
                    : 'Muéstralo en caja. Sirve solo en ${widget.businessName}, una vez, durante 5 minutos.',
              ),
              const SizedBox(height: AppSpacing.md),
              if (token == null) ...[
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Monto'),
                ),
                if (state.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(state.errorMessage!),
                ],
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: state.creating
                      ? null
                      : () {
                          final amount = num.tryParse(
                            _amount.text.replaceAll(',', '.'),
                          );
                          if (amount == null || amount <= 0) return;
                          context.read<LoyaltyTokenBloc>().add(
                            LoyaltyTokenCreate(
                              businessId: widget.businessId,
                              amount: amount,
                              purpose: widget.purpose,
                            ),
                          );
                        },
                  child: Text(state.creating ? 'Generando...' : 'Generar código'),
                ),
              ] else ...[
                Center(
                  child: QrImageView(
                    data: token.token,
                    size: 220,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                SelectableText(
                  token.token,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  _left == Duration.zero
                      ? 'El código venció.'
                      : 'Vence en ${_left.inMinutes.remainder(60).toString().padLeft(2, '0')}:${(_left.inSeconds.remainder(60)).toString().padLeft(2, '0')}',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: token.token));
                    await CiervoShare.shareText(token.token, subject: 'Cashback Ciervo');
                  },
                  child: const Text('Copiar y compartir'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
