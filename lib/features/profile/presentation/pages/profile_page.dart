import '../../../favorites/presentation/pages/favorites_page.dart';
import '../../../delivery/presentation/pages/customer_orders_page.dart';
import '../../../../shared/widgets/ciervo_user_id_badge.dart';
import '../../../../core/experience/operational_session_id.dart';
import '../../../../core/experience/experience_mode_bloc.dart';
import '../../../../app/app_router.dart';
import 'package:go_router/go_router.dart';
// ignore_for_file: unused_element_parameter

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/network/network_client.dart';
import '../../../../core/kids/selected_kid_context.dart';
import '../../../../shared/widgets/kids_mode_banner.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../core/utils/input_validators.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../../shared/widgets/ciervo_logo_mark.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../notifications/presentation/pages/notifications_page.dart';
// import '../../../kids/presentation/pages/kids_page.dart';
// import '../../../memberships/presentation/pages/membership_page.dart';
import '../../../kyc/presentation/pages/kyc_page.dart';
// import '../../../family_payments/presentation/pages/parent_payment_history_page.dart';
import '../../../universal_nfc/presentation/pages/payment_methods_page.dart';
import '../../../trans_conecta_pay/nfc_cards_page.dart';
import '../../../trans_conecta_pay/nfc_cards_repository.dart';
// import '../../../wallet/presentation/pages/nfc_physical_cards_page.dart';
// import '../../../cashback/presentation/pages/cashback_page.dart';
// import '../../../qr_wallet/presentation/pages/qr_wallet_page.dart';
// import '../../../delivery/presentation/pages/delivery_page.dart';
// import '../../../bonuses/presentation/pages/bonuses_pages.dart';
import '../widgets/profile_photo_image.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../widgets/email_verification_sheet.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';
import 'edit_profile_page.dart';
import 'settings_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ProfileBloc(getIt<ProfileRepository>(), getIt<WalletRepository>())
            ..add(ProfileLoad()),
      child: const _ProfileView(),
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Perfil')),
          body: Column(
            children: [
              ListenableBuilder(
                listenable: getIt<SelectedKidContext>(),
                builder: (context, _) => KidsModeBanner(
                  kidContext: getIt<SelectedKidContext>(),
                  onExit: getIt<SelectedKidContext>().clear,
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () =>
                      context.read<ProfileBloc>().run(ProfileLoad()),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.md,
                          AppSpacing.lg,
                          AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: switch (state.status) {
                            ProfileStatus.initial || ProfileStatus.loading =>
                              const CiervoLoadingState(itemCount: 4),
                            ProfileStatus.empty => const CiervoEmptyState(
                              title: 'Perfil no disponible',
                              description:
                                  'Sincroniza tu cuenta para continuar.',
                            ),
                            ProfileStatus.failure => CiervoErrorState(
                              title: 'No pudimos cargar tu perfil',
                              description:
                                  state.errorMessage ?? 'Intenta nuevamente.',
                              onRetry: () {
                                context.read<ProfileBloc>().add(ProfileLoad());
                              },
                            ),
                            _ => _ProfileContent(state: state),
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent({required this.state});

  final ProfileState state;

  @override
  Widget build(BuildContext context) {
    final profile = state.profile;
    if (profile == null) {
      return const CiervoEmptyState(
        title: 'Perfil no disponible',
        description: 'Vuelve a iniciar sesion para sincronizar tus datos.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProfileHeader(
          profile: profile,
          ciervoUserCode: state.ciervoUserCode,
          loadingCiervoId: state.isLoading,
        ),
        const SizedBox(height: AppSpacing.lg),
        _CompleteProfileBanner(profile: profile),
        const SizedBox(height: AppSpacing.lg),
        // _FamilyCard(
        // onTap: () => Navigator.of(
        // context,
        // ).push(MaterialPageRoute<void>(builder: (_) => const KidsPage())),
        // ),
        // const SizedBox(height: AppSpacing.lg),
        _AccountActions(profile: profile),
        const SizedBox(height: AppSpacing.lg),
        CiervoButton(
          label: 'Cerrar sesion',
          variant: CiervoButtonVariant.secondary,
          icon: Icons.logout,
          onPressed: () {
            context.read<ExperienceModeBloc>().add(
              const ExperienceModeRequireSelection(),
            );
            signOutWithAuthBloc();
          },
        ),
      ],
    );
  }
}

// class _FamilyCard extends StatelessWidget {
// const _FamilyCard({required this.onTap});

// final VoidCallback onTap;

// @override
// Widget build(BuildContext context) {
// final colors = Theme.of(context).colorScheme;
// return CiervoCard(
// padding: EdgeInsets.zero,
// child: InkWell(
// borderRadius: BorderRadius.circular(16),
// onTap: onTap,
// child: Padding(
// padding: const EdgeInsets.all(AppSpacing.md),
// child: Row(
// children: [
// CircleAvatar(
// backgroundColor: colors.primaryContainer,
// child: Icon(
// Icons.family_restroom,
// color: colors.onPrimaryContainer,
// ),
// ),
// const SizedBox(width: AppSpacing.md),
// const Expanded(
// child: Column(
// crossAxisAlignment: CrossAxisAlignment.start,
// children: [
// Text(
// 'Ciervo Kids / Familia',
// style: TextStyle(fontWeight: FontWeight.w700),
// ),
// SizedBox(height: AppSpacing.xxs),
// Text('Perfiles Kids, permisos y control parental.'),
// ],
// ),
// ),
// const Icon(Icons.chevron_right),
// ],
// ),
// ),
// ),
// );
// }
// }

class _ProfileHeader extends StatefulWidget {
  const _ProfileHeader({
    required this.profile,
    this.ciervoUserCode,
    this.loadingCiervoId = false,
  });

  final String? ciervoUserCode;
  final bool loadingCiervoId;

  final UserProfile profile;

  @override
  State<_ProfileHeader> createState() => _ProfileHeaderState();
}

class _ProfileHeaderState extends State<_ProfileHeader> {
  static const _maxPhotoBytes = 5 * 1024 * 1024;
  static const _extensions = {'jpg', 'jpeg', 'png', 'webp'};

  Future<void> _pickPhoto() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 92,
    );
    if (photo == null || !mounted) return;
    final extension = photo.name.split('.').last.toLowerCase();
    final length = await photo.length();
    if (!_extensions.contains(extension) || length > _maxPhotoBytes) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Usa JPG, JPEG, PNG o WEBP de máximo 5 MB.'),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    final upload = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Vista previa'),
        content: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.file(File(photo.path), height: 260, fit: BoxFit.cover),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Subir foto'),
          ),
        ],
      ),
    );
    if (upload == true && mounted) {
      await context.read<ProfileBloc>().run(
        ProfileUploadPhoto(path: photo.path, fileName: photo.name),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final profile = widget.profile;

    return CiervoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: colorScheme.primary,
                    child: profile.hasPhoto
                        ? ClipOval(
                            child: ProfilePhotoImage(
                              key: ValueKey(
                                '${profile.displayImageUrl}_${profile.photoUpdatedAt?.millisecondsSinceEpoch}',
                              ),
                              photoRef: profile.displayImageUrl,
                              imageUrl: profile.imageUrl ?? profile.photoUrl,
                              storagePath: profile.storagePath,
                              photoUpdatedAt: profile.photoUpdatedAt,
                              width: 68,
                              height: 68,
                              fallback: Text(profile.initials),
                            ),
                          )
                        : Text(
                            profile.initials,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(color: colorScheme.onPrimary),
                          ),
                  ),
                  Positioned(
                    right: -6,
                    bottom: -6,
                    child: IconButton.filledTonal(
                      tooltip: 'Cambiar foto',
                      onPressed: _pickPhoto,
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  profile.fullName,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          if (profile.email.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              profile.email,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _InfoChip(
                icon: profile.emailVerified
                    ? Icons.mark_email_read_outlined
                    : Icons.mark_email_unread_outlined,
                label: profile.emailVerified
                    ? 'Email verificado'
                    : 'Email sin verificar',
              ),
              if ((profile.countryCode ?? '').isNotEmpty)
                _InfoChip(
                  icon: Icons.public_outlined,
                  label: profile.countryCode!,
                ),
              if ((profile.username ?? '').isNotEmpty)
                _InfoChip(
                  icon: Icons.alternate_email,
                  label: DisplayFormatters.formatUsername(profile.username),
                ),
              if ((profile.displayOperationalSessionId ?? '').isNotEmpty)
                Builder(
                  builder: (context) {
                    final uiMode = context
                        .watch<ExperienceModeBloc>()
                        .state
                        .mode;
                    final raw = profile.displayOperationalSessionId!;
                    final mode = OperationalSessionId.resolveMode(
                      band: profile.operationalBand,
                      rawId: raw,
                      uiMode: uiMode,
                    );
                    return _InfoChip(
                      icon: OperationalSessionId.iconFor(
                        raw: raw,
                        band: profile.operationalBand,
                        mode: mode,
                      ),
                      label: raw.replaceFirst(
                        RegExp(r'^CIERVO(?=-|\s|$)', caseSensitive: false),
                        'Conecta',
                      ),
                    );
                  },
                ),
              _ProfileCiervoIdChip(
                code: widget.ciervoUserCode,
                loading: widget.loadingCiervoId,
                onRetry: () {
                  context.read<ProfileBloc>().add(ProfileRefreshCiervoId());
                },
              ),
              if (!profile.emailVerified && profile.email.isNotEmpty)
                ActionChip(
                  avatar: const Icon(
                    Icons.mark_email_unread_outlined,
                    size: 18,
                  ),
                  label: const Text('Verificar correo'),
                  onPressed: () =>
                      showEmailVerificationSheet(context, email: profile.email),
                ),
              _InfoChip(
                icon: Icons.verified_user_outlined,
                label: _profileStatus(profile),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _profileStatus(UserProfile profile) {
    final complete =
        profile.firstName.isNotEmpty &&
        profile.lastName.isNotEmpty &&
        profile.email.isNotEmpty;
    return complete ? 'Perfil activo' : 'Perfil por completar';
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _ProfileCiervoIdChip extends StatelessWidget {
  const _ProfileCiervoIdChip({
    required this.code,
    required this.loading,
    required this.onRetry,
  });

  final String? code;
  final bool loading;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading && (code == null || code!.isEmpty)) {
      return Chip(
        avatar: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        label: const Text('Obteniendo Conecta ID...'),
        visualDensity: VisualDensity.compact,
      );
    }

    final resolved = code?.trim();
    if (resolved != null && resolved.isNotEmpty) {
      return ActionChip(
        avatar: const Icon(Icons.badge_outlined, size: 18),
        label: Text(
          resolved.replaceFirst(
            RegExp(r'^CIERVO(?=-|\s|$)', caseSensitive: false),
            'Conecta',
          ),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        tooltip: 'Toca para copiar tu Conecta ID',
        onPressed: () => copyCiervoId(context, resolved),
        visualDensity: VisualDensity.compact,
      );
    }

    return ActionChip(
      avatar: const Icon(Icons.refresh, size: 18),
      label: const Text('Generar Conecta ID'),
      onPressed: onRetry,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _CompleteProfileBanner extends StatelessWidget {
  const _CompleteProfileBanner({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final complete =
        profile.firstName.isNotEmpty &&
        profile.lastName.isNotEmpty &&
        profile.email.isNotEmpty;
    if (complete) {
      return const SizedBox.shrink();
    }
    return CiervoCard(
      child: Row(
        children: [
          const Icon(Icons.edit_note_outlined),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Completa tu perfil para mantener tus datos y reservas actualizados.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountActions extends StatelessWidget {
  const _AccountActions({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return CiervoCard(
      child: Column(
        children: [
          _ActionTile(
            icon: Icons.verified_user_outlined,
            title: 'Verificación de identidad',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const KycPage())),
          ),
          _ActionTile(
            icon: Icons.credit_card_outlined,
            title: 'Mis tarjetas',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PaymentMethodsPage(),
              ),
            ),
          ),
          if (transConectaNfcCardsEnabled &&
              (Platform.isAndroid || Platform.isIOS))
            _ActionTile(
              icon: Icons.contactless_outlined,
              title: 'Tarjetas bancarias para NFC',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NfcCardsPage(
                    repository: NfcCardsRepository(getIt<NetworkClient>()),
                  ),
                ),
              ),
            ),
          // _ActionTile(
          // icon: Icons.contactless_outlined,
          // title: 'NFC de pago',
          // onTap: () => Navigator.of(context).push(
          // MaterialPageRoute<void>(
          // builder: (_) => const NfcPhysicalCardsPage(),
          // ),
          // ),
          // ),
          // _ActionTile(
          // icon: Icons.receipt_long_outlined,
          // title: 'Historial pagos familiares',
          // onTap: () => Navigator.of(context).push(
          // MaterialPageRoute<void>(
          // builder: (_) => const ParentPaymentHistoryPage(),
          // ),
          // ),
          // ),
          // _ActionTile(
          // icon: Icons.workspace_premium_outlined,
          // title: 'Mi Membresia',
          // onTap: () => Navigator.of(context).push(
          // MaterialPageRoute<void>(builder: (_) => const MembershipPage()),
          // ),
          // ),
          // _ActionTile(
          // icon: Icons.local_offer_outlined,
          // title: 'Bonos y cupones',
          // onTap: () => Navigator.of(context).push(
          // MaterialPageRoute<void>(
          // builder: (_) => const BonusesCatalogPage(),
          // ),
          // ),
          // ),
          // _ActionTile(
          // icon: Icons.card_giftcard_outlined,
          // title: 'Mis bonos',
          // onTap: () => Navigator.of(context).push(
          // MaterialPageRoute<void>(builder: (_) => const MyBonusesPage()),
          // ),
          // ),
          // _ActionTile(
          // icon: Icons.redeem_outlined,
          // title: 'Mis Beneficios',
          // onTap: () => Navigator.of(context).push(
          // MaterialPageRoute<void>(
          // builder: (_) => const QrWalletPage(initialTabIndex: 3),
          // ),
          // ),
          // ),
          // _ActionTile(
          // icon: Icons.savings_outlined,
          // title: 'Cashback y puntos',
          // onTap: () => Navigator.of(context).push(
          // MaterialPageRoute<void>(builder: (_) => const CashbackPage()),
          // ),
          // ),
          const Divider(),
          _ActionTile(
            icon: Icons.favorite_border,
            title: 'Mis Favoritos',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const FavoritesPage()),
            ),
          ),
          _ActionTile(
            icon: Icons.swap_horiz_rounded,
            title: 'Cambiar experiencia Dia / Noche',
            onTap: () => context.push(AppRoutePaths.experienceMode),
          ),
          _ActionTile(
            icon: Icons.receipt_long_outlined,
            title: 'Mis pedidos',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CustomerOrdersPage(),
              ),
            ),
          ),
          _ActionTile(
            icon: Icons.edit_outlined,
            title: 'Editar perfil',
            onTap: () => _openEditProfile(context),
          ),
          // _ActionTile(
          // icon: Icons.delivery_dining_outlined,
          // title: 'Trabajar como domiciliario',
          // onTap: () => Navigator.of(context).push(
          // MaterialPageRoute<void>(builder: (_) => const DeliveryPage()),
          // ),
          // ),
          _ActionTile(
            icon: Icons.notifications_outlined,
            title: 'Notificaciones',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const NotificationsPage(),
              ),
            ),
          ),
          _ActionTile(
            icon: Icons.settings_outlined,
            title: 'Configuracion',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SettingsPage(profile: profile),
              ),
            ),
          ),
          _ActionTile(
            icon: Icons.help_outline,
            title: 'Ayuda',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const HelpPage())),
          ),
        ],
      ),
    );
  }

  Future<void> _openEditProfile(BuildContext context) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EditProfilePage(profile: profile),
      ),
    );
    if (updated == true && context.mounted) {
      context.read<ProfileBloc>().add(ProfileLoad());
    }
  }

  // ignore: unused_element
  void _openComingSoon(BuildContext context, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: CiervoEmptyState(
              title: 'Funcionalidad disponible próximamente',
              description:
                  'Esta opción aún no está disponible en Trans Conecta.',
              icon: Icons.construction_outlined,
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.title,
    required this.onTap,
    this.icon,
    this.useCiervoLogo = false,
  });

  final IconData? icon;
  final bool useCiervoLogo;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: useCiervoLogo
          ? const CiervoLogoMark(size: 28)
          : Icon(icon ?? Icons.chevron_right),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({required this.profile, required this.isSaving});

  final UserProfile profile;
  final bool isSaving;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _emailController;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(
      text: widget.profile.firstName,
    );
    _lastNameController = TextEditingController(text: widget.profile.lastName);
    _emailController = TextEditingController(text: widget.profile.email);
  }

  @override
  void didUpdateWidget(covariant _ProfileForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id ||
        oldWidget.profile.email != widget.profile.email) {
      _firstNameController.text = widget.profile.firstName;
      _lastNameController.text = widget.profile.lastName;
      _emailController.text = widget.profile.email;
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    await context.read<ProfileBloc>().run(
      ProfileUpdate(
        firstName: _firstNameController.text,
        lastName: _lastNameController.text,
        email: _emailController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CiervoCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Datos personales',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _firstNameController,
              validator: (value) =>
                  InputValidators.requiredText(value ?? '', 'tu nombre'),
              decoration: const InputDecoration(
                hintText: 'Nombre',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _lastNameController,
              validator: (value) =>
                  InputValidators.requiredText(value ?? '', 'tu apellido'),
              decoration: const InputDecoration(
                hintText: 'Apellido',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _emailController,
              validator: (value) => InputValidators.email(value ?? ''),
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'Correo electronico',
                prefixIcon: Icon(Icons.mail_outline),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            CiervoButton(
              label: widget.isSaving ? 'Guardando' : 'Guardar cambios',
              icon: Icons.save_outlined,
              state: widget.isSaving
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
