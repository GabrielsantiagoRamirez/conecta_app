import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/session/auth_token_claims.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/lookup/person_directory_lookup.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../wallet/presentation/widgets/transfer_directory_actions.dart';
import '../../data/payment_engine_repository.dart';
import '../../domain/payment_engine_models.dart';
import '../bloc/payment_engine_bloc.dart';
import 'payment_engine_share_page.dart';

class PaymentEngineCreatePage extends StatelessWidget {
  const PaymentEngineCreatePage({this.forKids = false, super.key});

  final bool forKids;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PaymentEngineBloc(getIt<PaymentEngineRepository>()),
      child: _PaymentEngineCreateView(forKids: forKids),
    );
  }
}

class _PaymentEngineCreateView extends StatefulWidget {
  const _PaymentEngineCreateView({required this.forKids});

  final bool forKids;

  @override
  State<_PaymentEngineCreateView> createState() =>
      _PaymentEngineCreateViewState();
}

class _PaymentEngineCreateViewState extends State<_PaymentEngineCreateView> {
  final _amount = TextEditingController();
  final _concept = TextEditingController();
  final _payer = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _concept.dispose();
    _payer.dispose();
    super.dispose();
  }

  Future<bool> _isKidSession() async {
    final token = await getIt<SessionManager>().accessToken();
    if (token == null || token.isEmpty) return widget.forKids;
    return AuthTokenClaims.fromJwt(token).routeKind == 'Kid';
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PaymentEngineBloc, PaymentEngineState>(
      listenWhen: (previous, current) =>
          previous.effectSerial != current.effectSerial,
      listener: (context, state) {
        if (state.effect == PaymentEngineEffect.failed &&
            state.errorMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
        final created = state.request;
        if (state.effect == PaymentEngineEffect.created && created != null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => PaymentEngineSharePage(request: created),
            ),
          );
        }
      },
      builder: (context, state) {
        final busy = state.busy;
        return Scaffold(
          appBar: AppBar(title: const Text('Solicitar pago')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              CiervoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Ciervo genera un QR, link y PIN. No calculamos comisiones aquí.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (!widget.forKids) ...[
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          ChoiceChip(
                            label: const Text('Cobrar'),
                            selected: state.mode == 4,
                            onSelected: (_) => context
                                .read<PaymentEngineBloc>()
                                .add(PaymentEngineModeChanged(4)),
                          ),
                          ChoiceChip(
                            label: const Text('Paga por mí'),
                            selected: state.mode == 2,
                            onSelected: (_) => context
                                .read<PaymentEngineBloc>()
                                .add(PaymentEngineModeChanged(2)),
                          ),
                          ChoiceChip(
                            label: const Text('Autorízame'),
                            selected: state.mode == 3,
                            onSelected: (_) => context
                                .read<PaymentEngineBloc>()
                                .add(PaymentEngineModeChanged(3)),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    Text(
                      widget.forKids ? 'Tu tutor' : 'A quién',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (!widget.forKids) ...[
                      const SizedBox(height: AppSpacing.sm),
                      TransferDirectoryActions(
                        selected: state.directoryAction,
                        onSelected: _pickPayer,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _payer,
                        decoration: InputDecoration(
                          labelText: 'Usuario, Trans Conecta ID o código',
                          helperText: state.payerLabel,
                        ),
                      ),
                    ] else
                      Text(
                        'La autorización llega a tu tutor. Nunca uses su contraseña.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _amount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Monto'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _concept,
                      decoration: const InputDecoration(
                        labelText: 'Concepto',
                        hintText: 'Cena, taxi, yoga pants…',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Generar PIN de 6 dígitos'),
                      value: state.generatePin,
                      onChanged: (value) => context
                          .read<PaymentEngineBloc>()
                          .add(PaymentEngineGeneratePinChanged(value)),
                    ),
                    CiervoButton(
                      label: busy ? 'Creando…' : 'Crear cobro',
                      icon: Icons.qr_code_2,
                      onPressed: busy ? null : () => _submit(state),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickPayer(TransferDirectoryAction action) async {
    context.read<PaymentEngineBloc>().add(PaymentEngineDirectoryChanged(action));
    final outcome = await PersonDirectoryLookup.handle(context, action);
    if (!mounted || outcome == null) return;
    if (outcome.focus != null) return;
    final person = outcome.person;
    if (person == null) return;
    _payer.text = person.lookup;
    context.read<PaymentEngineBloc>().add(PaymentEnginePayerLabeled(person.subtitle));
  }

  Future<void> _submit(PaymentEngineState state) async {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.')) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Ingresa un monto válido.')));
      return;
    }
    final kid = widget.forKids || await _isKidSession();
    if (!mounted) return;
    final rawPayer = _payer.text.trim();
    await context.read<PaymentEngineBloc>().run(
      PaymentEngineCreateRequested(
        CreatePaymentEngineCommand(
          mode: kid ? 3 : state.mode,
          origin: kid ? 'KIDS' : 'USER',
          authorizationType: kid || state.mode == 3 ? 'PARENT' : 'NONE',
          payerUsername: rawPayer.startsWith('@') ? rawPayer.substring(1) : null,
          payerCiervoUserCode: rawPayer.startsWith('@') || rawPayer.isEmpty
              ? null
              : rawPayer,
          amount: amount,
          currency: CountryRegistration.currencyForCountry(
            CountryRegistration.defaultCountryCode(),
          ),
          concept: _concept.text.trim(),
          generatePin: state.generatePin,
        ),
      ),
    );
  }
}
