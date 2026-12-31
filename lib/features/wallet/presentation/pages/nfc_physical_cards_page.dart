import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/nfc/nfc_tag_reader.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../widgets/ciervo_digital_card.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../kids/domain/entities/child_profile.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../domain/entities/nfc_models.dart';
import '../../domain/entities/wallet_card.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../bloc/physical_nfc_cards_bloc.dart';
import '../../../universal_nfc/presentation/pages/payment_methods_page.dart';
import '../utils/nfc_navigation.dart';
import '../widgets/ciervo_physical_card_view.dart';

class NfcPhysicalCardsPage extends StatelessWidget {
  const NfcPhysicalCardsPage({this.walletCard, super.key});

  final WalletCard? walletCard;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PhysicalNfcCardsBloc(
        getIt<WalletRepository>(),
        getIt<KidsRepository>(),
      )..add(PhysicalNfcCardsStarted(walletCard)),
      child: _NfcPhysicalCardsView(walletCard: walletCard),
    );
  }
}

class _NfcPhysicalCardsView extends StatefulWidget {
  const _NfcPhysicalCardsView({this.walletCard});

  final WalletCard? walletCard;

  @override
  State<_NfcPhysicalCardsView> createState() => _NfcPhysicalCardsViewState();
}

class _NfcPhysicalCardsViewState extends State<_NfcPhysicalCardsView> {
  bool _nfcAvailable = false;
  bool _scanning = false;
  String _countryCode = CountryRegistration.defaultCountryCode();

  @override
  void initState() {
    super.initState();
    _checkNfc();
  }

  Future<void> _checkNfc() async {
    final available = await NfcTagReader.isAvailable();
    if (!mounted) return;
    setState(() => _nfcAvailable = available);
  }

  Future<void> _register(
    PhysicalNfcCardsState data, {
    String? presetUid,
  }) async {
    final card = data.walletCard ?? widget.walletCard;
    if (card == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona una tarjeta wallet primero.')),
      );
      return;
    }

    final uidController = TextEditingController(text: presetUid ?? '');
    final labelController = TextEditingController(text: 'Mi Pass');
    var country = _countryCode;
    var purpose = PhysicalNfcPurpose.pass;
    int? childProfileId;
    final saved = await showDialog<_NfcCardFormResult>(
      context: context,
      builder: (context) => _NfcCardFormDialog(
        title: 'Agregar tarjeta física',
        uidController: uidController,
        labelController: labelController,
        uidReadOnly: presetUid != null && presetUid.isNotEmpty,
        initialCountry: country,
        initialPurpose: purpose,
        children: data.children,
        showCountry: true,
      ),
    );
    if (saved == null || !mounted) return;
    country = saved.countryCode ?? country;
    purpose = saved.purpose;
    childProfileId = saved.childProfileId;
    final uid = uidController.text.trim().toUpperCase();
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa o escanea un UID válido.')),
      );
      return;
    }
    if (purpose == PhysicalNfcPurpose.kids && childProfileId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Elige un hijo para registrar la tarjeta Kids.'),
        ),
      );
      return;
    }
    setState(() => _countryCode = country);
    context.read<PhysicalNfcCardsBloc>().add(
      PhysicalNfcCardsRegister(
        cardId: card.id,
        cardUid: uid,
        label: labelController.text.trim(),
        countryCode: country,
        purpose: purpose,
        childProfileId: childProfileId,
        holderFirstName: saved.holderFirstName,
        holderLastName: saved.holderLastName,
        holderDocumentType: saved.holderDocumentType,
        holderDocumentNumber: saved.holderDocumentNumber,
        holderAge: saved.holderAge,
        holderGender: saved.holderGender,
      ),
    );
  }

  Future<void> _scanAndRegister(PhysicalNfcCardsState data) async {
    if (!_nfcAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Activa NFC en tu dispositivo para escanear.'),
        ),
      );
      return;
    }
    setState(() => _scanning = true);
    final uid = await NfcTagReader.readUid();
    if (!mounted) return;
    setState(() => _scanning = false);
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No pudimos leer el UID. Intenta de nuevo.'),
        ),
      );
      return;
    }
    await _register(data, presetUid: uid);
  }

  Future<void> _editLabel(
    PhysicalNfcCardsState data,
    PhysicalNfcCard card,
  ) async {
    final controller = TextEditingController(text: card.label);
    final saved = await showDialog<_NfcCardFormResult>(
      context: context,
      builder: (context) => _NfcCardFormDialog(
        title: 'Editar tarjeta',
        labelController: controller,
        initialPurpose: card.purpose,
        initialChildId: card.childProfileId,
        children: data.children,
      ),
    );
    if (saved == null || !mounted) return;
    final label = controller.text.trim();
    if (label.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La etiqueta no puede estar vacía.')),
      );
      return;
    }
    if (saved.purpose == PhysicalNfcPurpose.kids &&
        saved.childProfileId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elige un hijo para el tipo Kids.')),
      );
      return;
    }
    context.read<PhysicalNfcCardsBloc>().add(
      PhysicalNfcCardsUpdate(
        id: card.id,
        label: label,
        purpose: saved.purpose,
        childProfileId: saved.childProfileId,
      ),
    );
  }

  Future<void> _block(PhysicalNfcCard card) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bloquear tarjeta'),
        content: Text('¿Bloquear ${card.label} (${card.maskedUid})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Bloquear'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    context.read<PhysicalNfcCardsBloc>().add(PhysicalNfcCardsBlock(card.id));
  }

  Future<void> _unblock(PhysicalNfcCard card) async {
    context.read<PhysicalNfcCardsBloc>().add(PhysicalNfcCardsUnblock(card.id));
  }

  Future<void> _revoke(PhysicalNfcCard card) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar tarjeta física'),
        content: Text(
          '¿Revocar ${card.label}?\n\n'
          'Se podrá volver a registrar este UID en otra tarjeta.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Revocar'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    context.read<PhysicalNfcCardsBloc>().add(PhysicalNfcCardsRevoke(card.id));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PhysicalNfcCardsBloc, PhysicalNfcCardsState>(
      listenWhen: (previous, current) => previous.signal != current.signal,
      listener: (context, state) {
        final error = state.actionError;
        if (error != null) {
          handleNfcError(context, error);
          return;
        }
        final message = state.successMessage;
        if (message == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Tarjetas físicas Trans Conecta')),
          floatingActionButton: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FloatingActionButton.extended(
                heroTag: 'scan-nfc',
                onPressed: _scanning ? null : () => _scanAndRegister(state),
                icon: _scanning
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.nfc),
                label: Text(_scanning ? 'Leyendo NFC...' : 'Escanear NFC'),
              ),
              const SizedBox(height: AppSpacing.sm),
              FloatingActionButton.extended(
                heroTag: 'register-uid',
                onPressed: () => _register(state),
                icon: const Icon(Icons.add_card_outlined),
                label: const Text('Agregar tarjeta física'),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              final bloc = context.read<PhysicalNfcCardsBloc>();
              final done = bloc.stream.firstWhere(
                (next) => next.status != PhysicalNfcCardsStatus.loading,
              );
              bloc.add(const PhysicalNfcCardsReload());
              await done;
            },
            child: state.isLoading
                ? const CiervoLoadingState()
                : ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      CiervoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _nfcAvailable
                                      ? Icons.nfc
                                      : Icons.nfc_outlined,
                                  color: _nfcAvailable
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(context).colorScheme.outline,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    _nfcAvailable
                                        ? 'NFC activo en este dispositivo'
                                        : 'NFC no disponible — puedes ingresar el UID manualmente',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            const Text(
                              'El chip NFC solo tiene un UID. No guarda número de tarjeta, CVV ni PIN. '
                              'Asócialo a tu Pass/Kids/Move; el cobro usa el medio tokenizado en Mercado Pago, '
                              'no el Point como si este plástico fuera Mastercard.',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const PaymentMethodsPage(),
                                ),
                              ),
                              icon: const Icon(Icons.credit_card_outlined),
                              label: const Text(
                                'Medios de pago (Visa / Mastercard)',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (state.errorMessage != null) ...[
                        CiervoCard(child: Text(state.errorMessage!)),
                        const SizedBox(height: AppSpacing.md),
                        CiervoButton(
                          label: 'Reintentar',
                          onPressed: () => context
                              .read<PhysicalNfcCardsBloc>()
                              .add(const PhysicalNfcCardsReload()),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (state.cards.isEmpty && state.errorMessage == null)
                        const CiervoEmptyState(
                          title: 'Sin tarjetas físicas',
                          description:
                              'Acerca el plástico Trans Conecta para leer el UID (no el PAN). '
                              'Puedes agregar más de una y bloquearla de forma remota.',
                          icon: Icons.credit_card_outlined,
                        )
                      else
                        ...state.cards.map(
                          (card) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: CiervoCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      AppSpacing.md,
                                      AppSpacing.md,
                                      AppSpacing.md,
                                      AppSpacing.sm,
                                    ),
                                    child: CiervoPhysicalCardView(card: card),
                                  ),
                                  const Divider(height: 1),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      AppSpacing.sm,
                                      AppSpacing.sm,
                                      AppSpacing.sm,
                                      AppSpacing.sm,
                                    ),
                                    child: _PhysicalCardActions(
                                      onEdit: card.canEdit
                                          ? () => _editLabel(state, card)
                                          : null,
                                      onBlock: card.canBlock
                                          ? () => _block(card)
                                          : null,
                                      onUnblock: card.canUnblock
                                          ? () => _unblock(card)
                                          : null,
                                      onRevoke: card.canRevoke
                                          ? () => _revoke(card)
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 96),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _PhysicalCardActions extends StatelessWidget {
  const _PhysicalCardActions({
    this.onEdit,
    this.onBlock,
    this.onUnblock,
    this.onRevoke,
  });

  final VoidCallback? onEdit;
  final VoidCallback? onBlock;
  final VoidCallback? onUnblock;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final actions = <_ActionSpec>[
      if (onEdit != null)
        _ActionSpec(icon: Icons.edit_outlined, label: 'Editar', onTap: onEdit!),
      if (onBlock != null)
        _ActionSpec(
          icon: Icons.block_outlined,
          label: 'Bloquear',
          onTap: onBlock!,
        ),
      if (onUnblock != null)
        _ActionSpec(
          icon: Icons.lock_open_outlined,
          label: 'Desbloquear',
          onTap: onUnblock!,
        ),
      if (onRevoke != null)
        _ActionSpec(
          icon: Icons.delete_outline,
          label: 'Revocar',
          onTap: onRevoke!,
          destructive: true,
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();

    return Row(
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.xs),
          Expanded(child: _CardActionButton(spec: actions[i])),
        ],
      ],
    );
  }
}

class _ActionSpec {
  const _ActionSpec({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
}

class _CardActionButton extends StatelessWidget {
  const _CardActionButton({required this.spec});

  final _ActionSpec spec;

  @override
  Widget build(BuildContext context) {
    final color = spec.destructive
        ? Theme.of(context).colorScheme.error
        : CiervoBrandColors.gold;
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: AppRadii.control,
      child: InkWell(
        onTap: spec.onTap,
        borderRadius: AppRadii.control,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(spec.icon, size: 18, color: color),
              const SizedBox(height: 4),
              Text(
                spec.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NfcCardFormResult {
  const _NfcCardFormResult({
    required this.purpose,
    this.countryCode,
    this.childProfileId,
    this.holderFirstName,
    this.holderLastName,
    this.holderDocumentType,
    this.holderDocumentNumber,
    this.holderAge,
    this.holderGender,
  });

  final PhysicalNfcPurpose purpose;
  final String? countryCode;
  final int? childProfileId;
  final String? holderFirstName;
  final String? holderLastName;
  final String? holderDocumentType;
  final String? holderDocumentNumber;
  final int? holderAge;
  final String? holderGender;
}

class _NfcCardFormDialog extends StatefulWidget {
  const _NfcCardFormDialog({
    required this.title,
    required this.labelController,
    required this.initialPurpose,
    required this.children,
    this.uidController,
    this.uidReadOnly = false,
    this.initialCountry,
    this.initialChildId,
    this.showCountry = false,
  });

  final String title;
  final TextEditingController labelController;
  final TextEditingController? uidController;
  final bool uidReadOnly;
  final String? initialCountry;
  final PhysicalNfcPurpose initialPurpose;
  final int? initialChildId;
  final List<ChildProfile> children;
  final bool showCountry;

  @override
  State<_NfcCardFormDialog> createState() => _NfcCardFormDialogState();
}

class _NfcCardFormDialogState extends State<_NfcCardFormDialog> {
  late String? _country = widget.initialCountry;
  late PhysicalNfcPurpose _purpose = widget.initialPurpose;
  late int? _childId = widget.initialChildId;
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _docNumber = TextEditingController();
  final _age = TextEditingController();
  String _docType = 'TI';
  String _gender = 'No especificado';

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _docNumber.dispose();
    _age.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.uidController != null) ...[
              TextField(
                controller: widget.uidController,
                readOnly: widget.uidReadOnly,
                decoration: InputDecoration(
                  labelText: 'UID de la tarjeta',
                  hintText: '04A1B2C3D4',
                  helperText: widget.uidReadOnly
                      ? 'UID leído por NFC. No se podrá editar después.'
                      : 'Puedes registrar varias tarjetas; cada UID debe ser único.',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            TextField(
              controller: widget.labelController,
              decoration: const InputDecoration(
                labelText: 'Etiqueta',
                helperText: 'El UID no se puede cambiar después.',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Tipo de tarjeta',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 8,
              children: [
                for (final purpose in PhysicalNfcPurpose.values.where(
                  (purpose) => purpose != PhysicalNfcPurpose.move,
                ))
                  ChoiceChip(
                    selected: _purpose == purpose,
                    label: Text(purpose.label),
                    onSelected: (_) {
                      setState(() {
                        _purpose = purpose;
                        if (purpose != PhysicalNfcPurpose.kids) {
                          _childId = null;
                        }
                        if (widget.labelController.text.trim().isEmpty ||
                            _isDefaultLabel(widget.labelController.text)) {
                          widget.labelController.text = switch (purpose) {
                            PhysicalNfcPurpose.pass => 'Mi Pass',
                            PhysicalNfcPurpose.move => 'Transporte',
                            PhysicalNfcPurpose.kids => 'Kids',
                          };
                        }
                      });
                    },
                  ),
              ],
            ),
            if (_purpose == PhysicalNfcPurpose.kids) ...[
              const SizedBox(height: AppSpacing.sm),
              if (widget.children.isEmpty)
                const Text('No hay hijos activos para vincular esta tarjeta.')
              else
                DropdownButtonFormField<int>(
                  initialValue: _childId,
                  decoration: const InputDecoration(
                    labelText: 'Hijo vinculado',
                    prefixIcon: Icon(Icons.child_care_outlined),
                  ),
                  items: [
                    for (final child in widget.children)
                      if (int.tryParse(child.id) != null)
                        DropdownMenuItem(
                          value: int.parse(child.id),
                          child: Text(child.fullName),
                        ),
                  ],
                  onChanged: (value) => setState(() => _childId = value),
                ),
            ],
            if (widget.uidController != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Datos del titular',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              TextField(
                controller: _first,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              TextField(
                controller: _last,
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
                  DropdownMenuItem(value: 'RC', child: Text('Registro civil')),
                  DropdownMenuItem(value: 'RUN', child: Text('RUN')),
                  DropdownMenuItem(value: 'CC', child: Text('Cédula')),
                ],
                onChanged: (value) =>
                    setState(() => _docType = value ?? _docType),
              ),
              TextField(
                controller: _docNumber,
                decoration: const InputDecoration(labelText: 'Nº documento'),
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
                  DropdownMenuItem(value: 'Femenino', child: Text('Femenino')),
                  DropdownMenuItem(
                    value: 'Masculino',
                    child: Text('Masculino'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _gender = value ?? _gender),
              ),
            ],
            if (widget.showCountry) ...[
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: _country,
                decoration: const InputDecoration(
                  labelText: 'País de registro',
                  prefixIcon: Icon(Icons.public_outlined),
                ),
                items: const [
                  DropdownMenuItem(value: 'CO', child: Text('Colombia')),
                  DropdownMenuItem(value: 'CL', child: Text('Chile')),
                ],
                onChanged: (value) => setState(() => _country = value),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (widget.uidController != null &&
                (_first.text.trim().isEmpty ||
                    _last.text.trim().isEmpty ||
                    _docNumber.text.trim().isEmpty)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Completa nombre, apellido y documento del titular.',
                  ),
                ),
              );
              return;
            }
            Navigator.pop(
              context,
              _NfcCardFormResult(
                purpose: _purpose,
                countryCode: _country,
                childProfileId: _childId,
                holderFirstName: _first.text.trim(),
                holderLastName: _last.text.trim(),
                holderDocumentType: _docType,
                holderDocumentNumber: _docNumber.text.trim(),
                holderAge: int.tryParse(_age.text.trim()),
                holderGender: _gender,
              ),
            );
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }

  bool _isDefaultLabel(String value) {
    final text = value.trim().toLowerCase();
    return text.isEmpty ||
        text == 'mi pass' ||
        text == 'transporte' ||
        text == 'kids' ||
        text == 'mi tarjeta ciervo';
  }
}
