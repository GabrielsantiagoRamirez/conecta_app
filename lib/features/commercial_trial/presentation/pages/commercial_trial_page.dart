import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../data/commercial_trial_repository.dart';
import '../bloc/commercial_trial_bloc.dart';

class CommercialTrialPage extends StatelessWidget {
  const CommercialTrialPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CommercialTrialBloc(getIt<CommercialTrialRepository>())
        ..add(const CommercialTrialStarted()),
      child: const _CommercialTrialView(),
    );
  }
}

class _CommercialTrialView extends StatefulWidget {
  const _CommercialTrialView();

  @override
  State<_CommercialTrialView> createState() => _CommercialTrialViewState();
}

class _CommercialTrialViewState extends State<_CommercialTrialView> {
  final _form = GlobalKey<FormState>();
  final _businessName = TextEditingController();
  final _tradeName = TextEditingController();
  final _commune = TextEditingController();
  final _taxId = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _contactName = TextEditingController();
  final _email = TextEditingController();

  @override
  void dispose() {
    _businessName.dispose();
    _tradeName.dispose();
    _commune.dispose();
    _taxId.dispose();
    _address.dispose();
    _phone.dispose();
    _contactName.dispose();
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final country = context.read<CommercialTrialBloc>().state.country;
    context.read<CommercialTrialBloc>().add(
      CommercialTrialSubmit(
        businessName: _businessName.text,
        tradeName: _tradeName.text,
        commune: _commune.text,
        taxId: _taxId.text,
        address: _address.text,
        phone: _phone.text,
        contactName: _contactName.text,
        email: _email.text,
      ),
    );
    if (country.isEmpty) return;
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CommercialTrialBloc, CommercialTrialState>(
      listenWhen: (previous, current) => previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Prueba comercial')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              CiervoCard(
                child: Text(
                  'Solicita tu QR gratis y prueba Ciervo Club. Coordinamos una visita en 72 horas. El alta formal del negocio es otro trámite.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (state.doneMessage != null)
                CiervoCard(child: Text(state.doneMessage!))
              else
                Form(
                  key: _form,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _businessName,
                        decoration: const InputDecoration(
                          labelText: 'Nombre del negocio',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Obligatorio'
                            : null,
                      ),
                      TextFormField(
                        controller: _tradeName,
                        decoration: const InputDecoration(
                          labelText: 'Nombre de fantasía',
                        ),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: state.country,
                        decoration: const InputDecoration(labelText: 'País'),
                        items: [
                          for (final code
                              in CountryRegistration.paymentCountryCodes)
                            DropdownMenuItem(value: code, child: Text(code)),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            context.read<CommercialTrialBloc>().add(
                              CommercialTrialSetCountry(value),
                            );
                          }
                        },
                      ),
                      TextFormField(
                        controller: _commune,
                        decoration: const InputDecoration(labelText: 'Comuna'),
                      ),
                      TextFormField(
                        controller: _taxId,
                        decoration: const InputDecoration(
                          labelText: 'RUT / NIT / RFC',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Obligatorio'
                            : null,
                      ),
                      TextFormField(
                        controller: _address,
                        decoration: const InputDecoration(
                          labelText: 'Dirección',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Obligatorio'
                            : null,
                      ),
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Teléfono',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Obligatorio'
                            : null,
                      ),
                      TextFormField(
                        controller: _contactName,
                        decoration: const InputDecoration(
                          labelText: 'Persona de contacto',
                        ),
                      ),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email'),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      CiervoButton(
                        label: state.sending
                            ? 'Enviando…'
                            : 'Solicitar QR de prueba',
                        onPressed: state.sending ? null : _submit,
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
}
