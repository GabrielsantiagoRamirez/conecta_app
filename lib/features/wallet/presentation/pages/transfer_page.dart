import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/country/country_registration.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/lookup/person_directory_lookup.dart';
import '../../../../shared/widgets/currency_selector.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../profile/presentation/bloc/profile_snapshot_bloc.dart';
import '../../domain/entities/resolved_wallet_user.dart';
import '../../domain/entities/wallet_card.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../bloc/transfer_directory_bloc.dart';
import '../bloc/wallet_bloc.dart';
import '../bloc/wallet_event.dart';
import '../cubit/wallet_state.dart';
import '../widgets/ciervo_digital_card.dart';
import '../widgets/transfer_directory_actions.dart';

class TransferPage extends StatefulWidget {
  const TransferPage({this.card, this.initialCiervoCode, super.key});
  final WalletCard? card;
  final String? initialCiervoCode;

  @override
  State<TransferPage> createState() => _TransferPageState();
}

class _TransferPageState extends State<TransferPage> {
  final _codeController = TextEditingController();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _codeFocus = FocusNode();
  String _currency = CountryRegistration.currencyForCountry(
    CountryRegistration.defaultCountryCode(),
  );
  TransferDirectoryAction? _selectedAction = TransferDirectoryAction.ciervoId;
  String? _recipientLabel;
  bool _useProfileCurrency = false;

  @override
  void initState() {
    super.initState();
    _useProfileCurrency = widget.card?.currency.isNotEmpty != true;
    if (widget.initialCiervoCode != null) {
      _codeController.text = widget.initialCiervoCode!;
      _selectedAction = TransferDirectoryAction.ciervoId;
    }
    if (widget.card?.currency.isNotEmpty == true) {
      _currency = widget.card!.currency;
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  String get _lookupHint => switch (_selectedAction) {
    TransferDirectoryAction.username => '@usuario',
    TransferDirectoryAction.search => 'Trans Conecta ID, @usuario o nombre',
    _ => 'ID del destinatario',
  };

  String get _lookupLabel => switch (_selectedAction) {
    TransferDirectoryAction.username => 'Usuario',
    TransferDirectoryAction.search => 'Buscar destinatario',
    _ => 'Trans Conecta ID del destinatario',
  };

  Future<void> _onDirectoryAction(
    BuildContext context,
    TransferDirectoryAction action,
  ) async {
    setState(() => _selectedAction = action);
    final cubit = context.read<WalletBloc>();
    final outcome = await PersonDirectoryLookup.handle(context, action);
    if (!mounted || outcome == null) return;
    if (outcome.focus == PersonDirectoryFocus.ciervoId) {
      _codeFocus.requestFocus();
      return;
    }
    if (outcome.focus == PersonDirectoryFocus.username) {
      if (!_codeController.text.trim().startsWith('@') &&
          _codeController.text.trim().isEmpty) {
        _codeController.text = '@';
        _codeController.selection = const TextSelection.collapsed(offset: 1);
      }
      _codeFocus.requestFocus();
      return;
    }
    final person = outcome.person;
    if (person == null) return;
    await _applyLookup(cubit, person.lookup, displayName: person.displayName);
  }

  Future<void> _applyLookup(
    WalletBloc cubit,
    String lookup, {
    String? displayName,
  }) async {
    final normalized = lookup.trim();
    if (normalized.isEmpty) return;
    setState(() {
      _codeController.text = normalized;
      _recipientLabel = displayName;
    });
    cubit.add(WalletResolveUser(normalized));
  }

  void _toggleFavorite(BuildContext context, ResolvedWalletUser user) {
    context.read<TransferDirectoryBloc>().add(
      TransferDirectoryToggle(
        isFavorite: user.isFavorite,
        removeUserId: user.userId,
        addUserId: user.userId,
        ciervoUserCode: user.ciervoUserCode,
        username: user.username,
        announce: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => WalletBloc(getIt<WalletRepository>())),
        BlocProvider(
          create: (_) {
            final bloc = ProfileSnapshotBloc(getIt<ProfileRepository>());
            if (_useProfileCurrency) bloc.add(const ProfileSnapshotLoad());
            return bloc;
          },
        ),
        BlocProvider(
          create: (_) => TransferDirectoryBloc(getIt<WalletRepository>()),
        ),
      ],
      child: BlocListener<ProfileSnapshotBloc, ProfileSnapshotState>(
        listenWhen: (previous, current) =>
            _useProfileCurrency && previous.loaded != current.loaded,
        listener: (context, state) {
          final country = state.countryCode;
          if (country == null) return;
          setState(() {
            _currency = CountryRegistration.currencyForCountry(country);
          });
        },
        child: BlocListener<TransferDirectoryBloc, TransferDirectoryState>(
          listenWhen: (previous, current) => previous.signal != current.signal,
          listener: (context, state) {
            final message = state.successMessage ?? state.errorMessage;
            if (message != null) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(message)));
            }
            if (state.successMessage != null) {
              final user = context.read<WalletBloc>().state.resolvedUser;
              if (user == null) return;
              context.read<WalletBloc>().add(
                WalletResolveUser(
                  user.ciervoUserCode.isNotEmpty
                      ? user.ciervoUserCode
                      : user.handle,
                ),
              );
            }
          },
          child: BlocConsumer<WalletBloc, WalletState>(
            listener: (context, state) {
              final message = state.errorMessage ?? state.successMessage;
              if (message != null) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(message)));
              }
              final user = state.resolvedUser;
              if (user != null) {
                setState(() {
                  _recipientLabel = user.displayName;
                  if (user.ciervoUserCode.isNotEmpty &&
                      _codeController.text.trim().isEmpty) {
                    _codeController.text = user.ciervoUserCode;
                  }
                });
              }
            },
            builder: (context, state) {
              return Scaffold(
                appBar: AppBar(title: const Text('Transferir dinero')),
                body: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: pagePaddingOf(context),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: maxContentWidthOf(context),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CiervoCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  '¿A quién le envías?',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Busca por Trans Conecta ID, @usuario, contactos, favoritos o QR.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                TransferDirectoryActions(
                                  selected: _selectedAction,
                                  onSelected: (action) =>
                                      _onDirectoryAction(context, action),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          CiervoCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextField(
                                  controller: _codeController,
                                  focusNode: _codeFocus,
                                  textInputAction: TextInputAction.search,
                                  onSubmitted: (value) {
                                    if (value.trim().isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Escribe el Trans Conecta ID o @usuario del destinatario.',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    context.read<WalletBloc>().add(
                                      WalletResolveUser(value.trim()),
                                    );
                                  },
                                  decoration: InputDecoration(
                                    labelText: _lookupLabel,
                                    hintText: _lookupHint,
                                    prefixIcon: Icon(
                                      _selectedAction ==
                                              TransferDirectoryAction.username
                                          ? Icons.alternate_email
                                          : Icons.badge_outlined,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                CiervoButton(
                                  label: state.isLoading
                                      ? 'Buscando'
                                      : 'Resolver destinatario',
                                  icon: Icons.person_search_outlined,
                                  variant: CiervoButtonVariant.secondary,
                                  state: state.isLoading
                                      ? CiervoButtonState.loading
                                      : CiervoButtonState.normal,
                                  onPressed: state.isLoading
                                      ? null
                                      : () {
                                          final value = _codeController.text
                                              .trim();
                                          if (value.isEmpty) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Escribe el Trans Conecta ID o @usuario del destinatario.',
                                                ),
                                              ),
                                            );
                                            _codeFocus.requestFocus();
                                            return;
                                          }
                                          context.read<WalletBloc>().add(
                                            WalletResolveUser(value),
                                          );
                                        },
                                ),
                                if (state.resolvedUser != null) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  _RecipientPreview(
                                    user: state.resolvedUser!,
                                    fallbackLabel: _recipientLabel,
                                    onToggleFavorite: () => _toggleFavorite(
                                      context,
                                      state.resolvedUser!,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.lg),
                                TextField(
                                  controller: _amountController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'Monto',
                                    hintText: '0',
                                    prefixIcon: Icon(Icons.attach_money),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                CurrencySelector(
                                  value: _currency,
                                  onChanged: (value) =>
                                      setState(() => _currency = value),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                TextField(
                                  controller: _descriptionController,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    labelText: 'Mensaje (opcional)',
                                    hintText: 'Para el almuerzo',
                                    prefixIcon: Icon(Icons.notes_outlined),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                CiervoButton(
                                  label: state.isLoading
                                      ? 'Procesando'
                                      : 'Confirmar transferencia',
                                  icon: Icons.send_outlined,
                                  state: state.isLoading
                                      ? CiervoButtonState.loading
                                      : CiervoButtonState.normal,
                                  onPressed: state.isLoading
                                      ? null
                                      : () => _confirmTransfer(context),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _confirmTransfer(BuildContext context) async {
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;
    final target = _codeController.text.trim();
    if (target.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa destinatario y un monto válido.'),
        ),
      );
      return;
    }
    final card = widget.card;
    if (card != null && !card.canSpend(amount)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saldo disponible insuficiente (${DisplayFormatters.formatMoney(card.availableBalance, currency: card.currency.isNotEmpty ? card.currency : _currency)}).',
          ),
        ),
      );
      return;
    }
    final resolved = context.read<WalletBloc>().state.resolvedUser;
    final destinationLabel = resolved?.displayName ?? _recipientLabel ?? target;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar transferencia'),
        content: Text(
          'Enviar ${DisplayFormatters.formatMoney(amount, currency: _currency)} a $destinationLabel',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final resolvedCode = resolved?.ciervoUserCode.trim();
    context.read<WalletBloc>().add(
      WalletTransfer(
        targetCiervoUserCode: (resolvedCode != null && resolvedCode.isNotEmpty)
            ? resolvedCode
            : target,
        amount: amount,
        description: _descriptionController.text.trim(),
        walletCardId: widget.card?.id,
        currency: _currency,
      ),
    );
  }
}

class _RecipientPreview extends StatelessWidget {
  const _RecipientPreview({
    required this.user,
    required this.onToggleFavorite,
    this.fallbackLabel,
  });

  final ResolvedWalletUser user;
  final VoidCallback onToggleFavorite;
  final String? fallbackLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = user.displayName.isNotEmpty
        ? user.displayName
        : (fallbackLabel ?? 'Destinatario');
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: CiervoBrandColors.gold.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: CiervoBrandColors.gold.withValues(alpha: 0.18),
            backgroundImage: user.photoUrl != null && user.photoUrl!.isNotEmpty
                ? NetworkImage(user.photoUrl!)
                : null,
            child: user.photoUrl == null || user.photoUrl!.isEmpty
                ? Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: CiervoBrandColors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: Theme.of(context).textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (user.isVerified) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.verified,
                        size: 16,
                        color: CiervoBrandColors.gold,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    user.handle,
                    if (user.ciervoUserCode.isNotEmpty &&
                        user.handle != user.ciervoUserCode)
                      user.ciervoUserCode,
                    if (user.countryCode != null) user.countryCode!,
                    if (user.localCurrency != null) user.localCurrency!,
                  ].where((s) => s.trim().isNotEmpty).join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: user.isFavorite
                ? 'Quitar de favoritos'
                : 'Agregar a favoritos',
            onPressed: onToggleFavorite,
            icon: Icon(
              user.isFavorite ? Icons.star : Icons.star_outline,
              color: CiervoBrandColors.gold,
            ),
          ),
        ],
      ),
    );
  }
}
