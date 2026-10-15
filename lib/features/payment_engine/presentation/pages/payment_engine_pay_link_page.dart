import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../data/payment_engine_repository.dart';
import '../../data/pending_payment_link_store.dart';
import '../bloc/payment_engine_bloc.dart';
import 'payment_engine_confirm_page.dart';

class PaymentEnginePayLinkPage extends StatefulWidget {
  const PaymentEnginePayLinkPage({required this.token, super.key});

  final String token;

  @override
  State<PaymentEnginePayLinkPage> createState() =>
      _PaymentEnginePayLinkPageState();
}

class _PaymentEnginePayLinkPageState extends State<PaymentEnginePayLinkPage> {
  @override
  void initState() {
    super.initState();
    getIt<PendingPaymentLinkStore>().clear();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentEngineBloc(getIt<PaymentEngineRepository>())
        ..add(
          PaymentEngineResolveRequested(
            token: widget.token,
            payload: 'CIERVO:PAY:${widget.token}',
          ),
        ),
      child: const _PaymentEnginePayLinkView(),
    );
  }
}

class _PaymentEnginePayLinkView extends StatelessWidget {
  const _PaymentEnginePayLinkView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PaymentEngineBloc, PaymentEngineState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        final request = state.request;
        if (state.effect == PaymentEngineEffect.resolved && request != null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => PaymentEngineConfirmPage(request: request),
            ),
          );
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Link de pago')),
          body: state.errorMessage == null
              ? const CiervoLoadingState()
              : Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(state.errorMessage!),
                ),
        );
      },
    );
  }
}
