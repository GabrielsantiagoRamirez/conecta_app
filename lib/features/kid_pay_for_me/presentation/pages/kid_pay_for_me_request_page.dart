import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/lookup/business_lookup_hit.dart';
import '../../../../shared/lookup/business_lookup_page.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../bloc/kid_pay_for_me_request_bloc.dart';
import 'kid_payment_request_waiting_page.dart';

class KidPayForMeRequestPage extends StatelessWidget {
  const KidPayForMeRequestPage({
    this.businessId,
    this.businessName,
    this.commerceCiervoId,
    super.key,
  });

  final String? businessId;
  final String? businessName;
  final String? commerceCiervoId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidPayForMeRequestBloc(
        getIt<KidMeRepository>(),
        getIt<KidsRepository>(),
      )..add(KidPayForMeRequestStarted(businessId: businessId)),
      child: _KidPayForMeRequestView(businessName: businessName),
    );
  }
}

class _KidPayForMeRequestView extends StatefulWidget {
  const _KidPayForMeRequestView({this.businessName});

  final String? businessName;

  @override
  State<_KidPayForMeRequestView> createState() =>
      _KidPayForMeRequestViewState();
}

class _KidPayForMeRequestViewState extends State<_KidPayForMeRequestView> {
  final _amount = TextEditingController();
  final _description = TextEditingController();

  @override
  void initState() {
    super.initState();
    _amount.addListener(_onFieldsChanged);
    _description.addListener(_onFieldsChanged);
  }

  @override
  void dispose() {
    _amount.removeListener(_onFieldsChanged);
    _description.removeListener(_onFieldsChanged);
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  void _onFieldsChanged() {
    if (!mounted) return;
    setState(() {});
    final bloc = context.read<KidPayForMeRequestBloc>();
    bloc.add(
      KidPayForMeRequestPreview(
        amountText: _amount.text,
        commerceId: bloc.state.commerceId,
      ),
    );
  }

  Future<void> _pickCommerce() async {
    final picked = await Navigator.of(context).push<BusinessLookupHit>(
      MaterialPageRoute(
        builder: (_) => const BusinessLookupPage(title: 'Elegir comercio'),
      ),
    );
    if (!mounted || picked == null) return;
    final bloc = context.read<KidPayForMeRequestBloc>();
    bloc
      ..add(KidPayForMeRequestPickCommerce(picked))
      ..add(
        KidPayForMeRequestPreview(
          amountText: _amount.text,
          commerceId: int.tryParse(picked.id),
        ),
      );
  }

  bool _canSubmit(KidPayForMeRequestState state) {
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    final description = _description.text.trim();
    final shield = state.shield?.decision;
    final busy =
        state.status == KidPayForMeRequestStatus.submitting ||
        state.status == KidPayForMeRequestStatus.created;
    return !busy &&
        !state.previewing &&
        amount != null &&
        amount > 0 &&
        description.length >= 3 &&
        (state.tutors.isEmpty || state.selectedTutorCode != null) &&
        state.commerceId != null &&
        shield != null &&
        shield.canRequest &&
        !shield.lockSecurity &&
        (!shield.admissionReservation || state.admissionAccepted);
  }

  void _submit(KidPayForMeRequestState state) {
    if (!_canSubmit(state)) return;
    final commerceId = state.commerceId;
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    if (commerceId == null || amount == null) return;
    context.read<KidPayForMeRequestBloc>().add(
      KidPayForMeRequestSubmit(
        amount: amount,
        commerceId: commerceId,
        description: _description.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidPayForMeRequestBloc, KidPayForMeRequestState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        final requestId = state.createdRequestId;
        if (state.status != KidPayForMeRequestStatus.created ||
            requestId == null) {
          return;
        }
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => KidPaymentRequestWaitingPage(requestId: requestId),
          ),
        );
      },
      builder: (context, state) {
        final shield = state.shield?.decision;
        final busy = state.status == KidPayForMeRequestStatus.submitting;
        final commerceName = state.pickedCommerce?.name ?? widget.businessName;
        return Scaffold(
          appBar: AppBar(title: const Text('Solicitar pago')),
          body: SafeArea(
            child: ListView(
              padding: pagePaddingOf(context),
              children: [
                CiervoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (commerceName != null) ...[
                        Text(
                          commerceName,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (state.pickedCommerce != null)
                          Text(
                            state.pickedCommerce!.subtitle,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      Text(
                        'Tu tutor recibirá la solicitud. El pago lo hace el comercio '
                        'con un token de 3 minutos; tú no cobras desde esta app.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Moneda de la solicitud: ${state.currency} '
                        '(${CountryRegistration.countryLabel(state.country)}).',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (state.commerceId == null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        CiervoButton(
                          label: 'Buscar o escanear comercio',
                          icon: Icons.storefront_outlined,
                          variant: CiervoButtonVariant.secondary,
                          onPressed: _pickCommerce,
                        ),
                      ] else ...[
                        const SizedBox(height: AppSpacing.sm),
                        TextButton.icon(
                          onPressed: _pickCommerce,
                          icon: const Icon(Icons.storefront_outlined),
                          label: const Text('Cambiar comercio'),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (state.loadingMeta)
                  const LinearProgressIndicator()
                else if (state.tutors.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: state.selectedTutorCode,
                    decoration: const InputDecoration(
                      labelText: 'Tutor',
                      prefixIcon: Icon(Icons.family_restroom_outlined),
                    ),
                    items: [
                      ...state.tutors.map(
                        (tutor) => DropdownMenuItem<String?>(
                          value: '${tutor['ciervoUserCode']}',
                          child: Text(
                            '${tutor['displayName'] ?? tutor['name'] ?? 'Tutor'}',
                          ),
                        ),
                      ),
                    ],
                    onChanged: busy
                        ? null
                        : (value) => context.read<KidPayForMeRequestBloc>().add(
                            KidPayForMeRequestSelectTutor(value),
                          ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                TextField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Monto',
                    prefixText: '\$ ',
                    suffixText: state.currency,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _description,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Descripción',
                    hintText: 'Ej: Quiero comprar una hamburguesa',
                  ),
                ),
                if (state.previewing) ...[
                  const SizedBox(height: AppSpacing.md),
                  const LinearProgressIndicator(),
                ],
                if (shield != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  _ShieldBanner(decision: shield),
                ],
                if (shield?.lockSecurity == true) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'CIERVO Shield bloqueó la cuenta. Tu tutor principal debe desbloquearla.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (shield?.requiresParentApproval == true) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Tu tutor Master debe aprobar esta solicitud.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (shield?.admissionReservation == true)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: state.admissionAccepted,
                    onChanged: busy
                        ? null
                        : (value) => context.read<KidPayForMeRequestBloc>().add(
                            KidPayForMeRequestAcceptAdmission(value ?? false),
                          ),
                    title: const Text(
                      'Acepto la reserva / política de admisión',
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
                  label: busy ? 'Enviando...' : 'Enviar solicitud',
                  icon: Icons.send_outlined,
                  onPressed: _canSubmit(state) ? () => _submit(state) : null,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ShieldBanner extends StatelessWidget {
  const _ShieldBanner({required this.decision});

  final ShieldDecision decision;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final blocked = decision.rejected;
    final flags = <(String, bool)>[
      ('Comercio activo', decision.merchantActive),
      ('Afiliado Ciervo', decision.affiliated),
      ('Edad permitida', decision.ageAllowed),
      ('Horario', decision.scheduleAllowed),
      ('Categoría', decision.categoryAllowed),
      ('Ubicación', decision.geoAllowed),
      ('Límite diario', decision.dailyLimitAvailable),
      ('Límite mensual', decision.monthlyLimitAvailable),
      ('Saldo', decision.balanceAvailable),
      ('Cuenta Kids activa', decision.kidsAccountActive),
    ];
    return Material(
      color: blocked ? scheme.errorContainer : scheme.secondaryContainer,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              decision.uiMessage ??
                  (blocked
                      ? 'Shield no autoriza esta solicitud.'
                      : 'Shield validó el comercio y el monto.'),
              style: TextStyle(
                color: blocked
                    ? scheme.onErrorContainer
                    : scheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (decision.merchantName != null) ...[
              const SizedBox(height: 4),
              Text(decision.merchantName!),
            ],
            const SizedBox(height: 8),
            ...flags.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    Icon(
                      item.$2 ? Icons.check_circle : Icons.cancel,
                      size: 16,
                      color: item.$2 ? scheme.primary : scheme.error,
                    ),
                    const SizedBox(width: 6),
                    Text(item.$1),
                  ],
                ),
              ),
            ),
            if (decision.securityMaxAttempts > 0)
              Text(
                'Intentos Shield: ${decision.securityAttempts} / ${decision.securityMaxAttempts}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
