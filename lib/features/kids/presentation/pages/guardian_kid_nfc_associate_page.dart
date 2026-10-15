import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/nfc/nfc_tag_reader.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../domain/repositories/kids_repository.dart';
import '../bloc/guardian_kid_nfc_bloc.dart';

class GuardianKidNfcAssociatePage extends StatelessWidget {
  const GuardianKidNfcAssociatePage({
    required this.childId,
    required this.childName,
    super.key,
  });

  final String childId;
  final String childName;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GuardianKidNfcBloc(
        getIt<KidsRepository>(),
        childId: childId,
      )..add(GuardianKidNfcStarted()),
      child: _GuardianKidNfcAssociateView(childName: childName),
    );
  }
}

class _GuardianKidNfcAssociateView extends StatefulWidget {
  const _GuardianKidNfcAssociateView({required this.childName});

  final String childName;

  @override
  State<_GuardianKidNfcAssociateView> createState() =>
      _GuardianKidNfcAssociateViewState();
}

class _GuardianKidNfcAssociateViewState
    extends State<_GuardianKidNfcAssociateView> {
  final _uidController = TextEditingController();
  final _labelController = TextEditingController(text: 'Tarjeta escolar');
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _docNumber = TextEditingController();
  final _age = TextEditingController();
  String _docType = 'TI';
  String _gender = 'No especificado';
  String? _selectedCardId;
  bool _scanning = false;
  bool _nfcAvailable = false;
  bool _cardsReady = false;
  int _seenEffectId = 0;

  @override
  void initState() {
    super.initState();
    _checkNfc();
  }

  @override
  void dispose() {
    _uidController.dispose();
    _labelController.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _docNumber.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _checkNfc() async {
    final available = await NfcTagReader.isAvailable();
    if (mounted) setState(() => _nfcAvailable = available);
  }

  String? _cardId(Map<String, dynamic>? card) {
    if (card == null) return null;
    final raw = card['id'] ?? card['cardId'] ?? card['walletCardId'];
    return raw?.toString();
  }

  String _cardLabel(Map<String, dynamic> card) {
    final name = DisplayFormatters.safeText(
      card['displayName'] ?? card['name'],
      fallback: 'Wallet Kids',
    );
    final balance = card['availableBalance'] ?? card['balance'];
    final currency = DisplayFormatters.safeText(
      card['currency'],
      fallback: 'COP',
    );
    if (balance == null) return name;
    return '$name · ${DisplayFormatters.formatMoney(balance, currency: currency)}';
  }

  Future<void> _scanUid() async {
    if (!_nfcAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Activa NFC en tu dispositivo.')),
      );
      return;
    }
    setState(() => _scanning = true);
    final uid = await NfcTagReader.readUid();
    if (!mounted) return;
    setState(() => _scanning = false);
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No pudimos leer el UID.')));
      return;
    }
    setState(() => _uidController.text = uid);
  }

  void _associate() {
    final cardId = _selectedCardId;
    final uid = _uidController.text.trim().toUpperCase();
    final label = _labelController.text.trim();
    if (cardId == null || cardId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona la wallet del menor.')),
      );
      return;
    }
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escanea o ingresa el UID NFC.')),
      );
      return;
    }
    if (label.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa una etiqueta para la tarjeta.')),
      );
      return;
    }
    if (_firstName.text.trim().isEmpty ||
        _lastName.text.trim().isEmpty ||
        _docNumber.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa nombre, apellido y documento del titular.'),
        ),
      );
      return;
    }
    context.read<GuardianKidNfcBloc>().add(
      GuardianKidNfcAssociate(
        childName: widget.childName,
        cardId: cardId,
        cardUid: uid,
        label: label,
        holderFirstName: _firstName.text.trim(),
        holderLastName: _lastName.text.trim(),
        holderDocumentType: _docType,
        holderDocumentNumber: _docNumber.text.trim(),
        holderAge: int.tryParse(_age.text.trim()),
        holderGender: _gender,
      ),
    );
  }

  void _generatePublicId() {
    final cardId = _selectedCardId;
    if (cardId == null || cardId.isEmpty) return;
    context.read<GuardianKidNfcBloc>().add(
      GuardianKidNfcGeneratePublicId(cardId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<GuardianKidNfcBloc, GuardianKidNfcState>(
      listenWhen: (previous, current) =>
          previous.effectId != current.effectId ||
          previous.status != current.status,
      listener: (context, state) {
        if (!_cardsReady && state.status == GuardianKidNfcStatus.ready) {
          setState(() {
            _selectedCardId ??= _cardId(state.cards.firstOrNull);
            _cardsReady = true;
          });
        }
        if (state.effectId == _seenEffectId) return;
        _seenEffectId = state.effectId;
        final effect = state.effect;
        if (effect == null) return;
        if (effect.copyText != null) {
          Clipboard.setData(ClipboardData(text: effect.copyText!));
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(effect.message)));
        if (effect.pop) Navigator.of(context).pop(true);
      },
      builder: (context, state) {
        final waiting =
            state.status == GuardianKidNfcStatus.initial ||
            state.status == GuardianKidNfcStatus.loading ||
            !_cardsReady;
        final selectedCardId =
            _selectedCardId ?? _cardId(state.cards.firstOrNull);
        return Scaffold(
          appBar: AppBar(title: Text('NFC · ${widget.childName}')),
          body: waiting
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: pagePaddingOf(context),
                  children: [
                    CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Vincular tarjeta física',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          const Text(
                            'El menor puede escanear la tarjeta en su app, pero el registro '
                            'oficial lo hace el tutor con este formulario.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (state.cards.isEmpty)
                      const Text('Este menor aún no tiene wallet activa.')
                    else
                      DropdownButtonFormField<String>(
                        initialValue: selectedCardId,
                        decoration: const InputDecoration(
                          labelText: 'Wallet del menor',
                          prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                        ),
                        items: state.cards
                            .map(
                              (card) => DropdownMenuItem(
                                value: _cardId(card),
                                child: Text(_cardLabel(card)),
                              ),
                            )
                            .toList(),
                        onChanged: state.submitting
                            ? null
                            : (value) =>
                                  setState(() => _selectedCardId = value),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _uidController,
                      decoration: const InputDecoration(
                        labelText: 'UID NFC',
                        prefixIcon: Icon(Icons.nfc),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoButton(
                      label: _scanning ? 'Leyendo NFC...' : 'Escanear tarjeta',
                      icon: Icons.sensors,
                      state: _scanning
                          ? CiervoButtonState.loading
                          : CiervoButtonState.normal,
                      onPressed: _scanning ? null : _scanUid,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _labelController,
                      decoration: const InputDecoration(
                        labelText: 'Etiqueta',
                        prefixIcon: Icon(Icons.label_outline),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Datos del titular',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    const Text(
                      'Quedan en el perfil. La tarjeta digital no muestra documento, edad ni género.',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _firstName,
                      decoration: const InputDecoration(labelText: 'Nombre'),
                    ),
                    TextField(
                      controller: _lastName,
                      decoration: const InputDecoration(labelText: 'Apellido'),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _docType,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de documento',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'TI',
                          child: Text('Tarjeta de identidad'),
                        ),
                        DropdownMenuItem(
                          value: 'RC',
                          child: Text('Registro civil'),
                        ),
                        DropdownMenuItem(value: 'RUN', child: Text('RUN')),
                        DropdownMenuItem(value: 'CC', child: Text('Cédula')),
                      ],
                      onChanged: (value) =>
                          setState(() => _docType = value ?? _docType),
                    ),
                    TextField(
                      controller: _docNumber,
                      decoration: const InputDecoration(
                        labelText: 'Nº documento',
                      ),
                    ),
                    TextField(
                      controller: _age,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Edad'),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _gender,
                      decoration: const InputDecoration(labelText: 'Género'),
                      items: const [
                        DropdownMenuItem(
                          value: 'No especificado',
                          child: Text('No especificado'),
                        ),
                        DropdownMenuItem(
                          value: 'Femenino',
                          child: Text('Femenino'),
                        ),
                        DropdownMenuItem(
                          value: 'Masculino',
                          child: Text('Masculino'),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _gender = value ?? _gender),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    CiervoButton(
                      label: state.submitting
                          ? 'Vinculando...'
                          : 'Vincular tarjeta NFC',
                      icon: Icons.link,
                      state: state.submitting
                          ? CiervoButtonState.loading
                          : CiervoButtonState.normal,
                      onPressed: state.submitting ? null : _associate,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: selectedCardId == null
                          ? null
                          : _generatePublicId,
                      icon: const Icon(Icons.badge_outlined),
                      label: const Text('Generar ID público (KIDS-...)'),
                    ),
                    if (state.publicId != null && state.publicId!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      CiervoCard(
                        child: Text(
                          'ID público: ${state.publicId}',
                          style: Theme.of(context).textTheme.titleMedium,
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
