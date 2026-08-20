import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart'
    as kids_v2;
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../../../kids_v2/presentation/controllers/kids_shield_controller.dart';

class KidPayForMeRequestPage extends StatefulWidget {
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
  State<KidPayForMeRequestPage> createState() => _KidPayForMeRequestPageState();
}

class _KidPayForMeRequestPageState extends State<KidPayForMeRequestPage> {
  final _repository = getIt<KidMeRepository>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  late final KidsShieldController _shieldController;
  List<Map<String, dynamic>> _tutors = const [];
  String? _selectedTutorCode;
  int? _familyConversationId;
  final String _idempotencyKey = IdempotencyKey.generate('kid-pinduck');
  String _currency = 'COP';
  String _country = 'CO';
  bool _loadingMeta = true;
  bool _submitting = false;
  bool _previewing = false;
  bool _admissionAccepted = false;
  String? _error;
  KidsShieldState? _shield;
  Timer? _previewDebounce;

  int? get _commerceId => int.tryParse(widget.businessId ?? '');

  @override
  void initState() {
    super.initState();
    _shieldController = KidsShieldController(getIt<kids_v2.KidsRepository>());
    _amount.addListener(_onFieldsChanged);
    _description.addListener(_onFieldsChanged);
    _loadMeta();
  }

  void _onFieldsChanged() {
    setState(() {});
    _schedulePreview();
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    final description = _description.text.trim();
    final shield = _shield?.decision;
    return !_submitting &&
        !_previewing &&
        amount != null &&
        amount > 0 &&
        description.length >= 3 &&
        _selectedTutorCode != null &&
        _commerceId != null &&
        _familyConversationId != null &&
        shield != null &&
        shield.canRequest &&
        (!shield.admissionReservation || _admissionAccepted);
  }

  Future<void> _loadMeta() async {
    final profileResult = await _repository.profile();
    final tutorsResult = await _repository.tutors();
    final familyChatResult = await _repository.familyChat();
    if (!mounted) return;
    profileResult.when(
      success: (profile) {
        final code = profile.countryCode.trim().toUpperCase();
        _country = code.isNotEmpty ? code : 'CO';
        _currency = CountryRegistration.currencyForCountry(_country);
      },
      failure: (_) {},
    );
    tutorsResult.when(
      success: (items) => setState(() {
        _tutors = items;
        if (items.isNotEmpty) {
          final primary = items.cast<Map<String, dynamic>>().firstWhere(
            (item) => item['isPrimaryGuardian'] == true,
            orElse: () => items.first,
          );
          final code = '${primary['ciervoUserCode'] ?? ''}'.trim();
          _selectedTutorCode = code.isEmpty ? null : code;
        }
        _loadingMeta = false;
      }),
      failure: (_) => setState(() => _loadingMeta = false),
    );
    familyChatResult.when(
      success: (conversation) =>
          _familyConversationId = int.tryParse(conversation.id),
      failure: (_) {},
    );
  }

  void _schedulePreview() {
    _previewDebounce?.cancel();
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    if (_commerceId == null || amount == null || amount <= 0) {
      setState(() => _shield = null);
      return;
    }
    _previewDebounce = Timer(const Duration(milliseconds: 450), _runPreview);
  }

  Future<void> _runPreview() async {
    final commerceId = _commerceId;
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    if (commerceId == null || amount == null || amount <= 0) return;
    setState(() {
      _previewing = true;
      _error = null;
    });
    try {
      final location = await getIt<LocationService>().currentLocation();
      final result = await _shieldController.previewPaymentRequest(
        commerceId: commerceId,
        amount: amount,
        currency: _currency,
        latitude: location.latitude,
        longitude: location.longitude,
      );
      if (!mounted) return;
      result.when(
        success: (shield) => setState(() {
          _shield = shield;
          _previewing = false;
          _error = shield.rejected ? shield.decision.uiMessage : null;
          if (shield.decision.admissionReservation == false) {
            _admissionAccepted = false;
          }
        }),
        failure: (error) => setState(() {
          _previewing = false;
          _shield = null;
          _error = UserErrorMessage.from(error);
        }),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _previewing = false;
        _shield = null;
        _error =
            'Necesitamos tu ubicación para validar el comercio. '
            '${UserErrorMessage.from(error)}';
      });
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final amount = double.parse(_amount.text.replaceAll(',', '').trim());
    final commerceId = _commerceId!;
    final conversationId = _familyConversationId!;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final location = await getIt<LocationService>().currentLocation();
      final result = await getIt<kids_v2.KidsRepository>().createPaymentRequest(
        PayForMeCommand(
          businessId: commerceId,
          amount: amount,
          idempotencyKey: _idempotencyKey,
          description: _description.text.trim(),
          currency: _currency,
          payerCiervoUserCode: _selectedTutorCode,
          chatConversationId: conversationId,
          latitude: location.latitude,
          longitude: location.longitude,
        ),
      );

      if (!mounted) return;
      result.when(
        success: (_) {
          Navigator.of(context).pop(true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Solicitud enviada. Tu tutor la verá en el chat familiar.',
              ),
            ),
          );
        },
        failure: (error) => setState(() {
          _error = UserErrorMessage.from(error);
          _submitting = false;
        }),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = UserErrorMessage.from(error);
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final shield = _shield?.decision;
    return Scaffold(
      appBar: AppBar(title: const Text('Pinduck')),
      body: SafeArea(
        child: ListView(
          padding: pagePaddingOf(context),
          children: [
            CiervoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.businessName != null) ...[
                    Text(
                      widget.businessName!,
                      style: Theme.of(context).textTheme.titleLarge,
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
                    'Moneda de la solicitud: $_currency '
                    '(${CountryRegistration.countryLabel(_country)}).',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (_commerceId == null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Para pagar en un comercio, ábrelo desde Comercios y '
                      'usa Pinduck allí. Así Shield valida el lugar exacto.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_loadingMeta)
              const LinearProgressIndicator()
            else if (_tutors.isNotEmpty) ...[
              DropdownButtonFormField<String?>(
                initialValue: _selectedTutorCode,
                decoration: const InputDecoration(
                  labelText: 'Tutor',
                  prefixIcon: Icon(Icons.family_restroom_outlined),
                ),
                items: [
                  ..._tutors.map(
                    (tutor) => DropdownMenuItem<String?>(
                      value: '${tutor['ciervoUserCode']}',
                      child: Text(
                        '${tutor['displayName'] ?? tutor['name'] ?? 'Tutor'}',
                      ),
                    ),
                  ),
                ],
                onChanged: _submitting
                    ? null
                    : (value) => setState(() => _selectedTutorCode = value),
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
                suffixText: _currency,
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
            if (_previewing) ...[
              const SizedBox(height: AppSpacing.md),
              const LinearProgressIndicator(),
            ],
            if (shield != null) ...[
              const SizedBox(height: AppSpacing.md),
              _ShieldBanner(decision: shield),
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
                value: _admissionAccepted,
                onChanged: _submitting
                    ? null
                    : (value) =>
                          setState(() => _admissionAccepted = value ?? false),
                title: const Text('Acepto la reserva / política de admisión'),
              ),
            if (_familyConversationId == null && !_loadingMeta) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Falta el chat familiar para enviar la solicitud.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            CiervoButton(
              label: _submitting ? 'Enviando...' : 'Enviar solicitud',
              icon: Icons.send_outlined,
              onPressed: _canSubmit ? _submit : null,
            ),
          ],
        ),
      ),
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
    return Material(
      color: blocked ? scheme.errorContainer : scheme.secondaryContainer,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          decision.uiMessage ??
              (blocked
                  ? 'Shield no autoriza esta solicitud.'
                  : 'Shield validó el comercio y el monto.'),
          style: TextStyle(
            color: blocked
                ? scheme.onErrorContainer
                : scheme.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}
