import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../../../kid_me/domain/entities/kid_me_profile.dart';
import '../../../kid_nfc/presentation/pages/kid_nfc_device_registration_page.dart';
import '../../../kid_wallet/presentation/pages/kid_wallet_page.dart';
import '../bloc/kid_profile_bloc.dart';

class KidProfilePage extends StatelessWidget {
  const KidProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidProfileBloc(
        getIt<KidMeRepository>(),
        getIt<AuthRepository>(),
      )..add(const KidProfileStarted()),
      child: const _KidProfileView(),
    );
  }
}

class _KidProfileView extends StatelessWidget {
  const _KidProfileView();

  String? _nicknameOf(KidMeProfile profile) {
    final nick = DisplayFormatters.safeText(profile.nickname);
    final display = DisplayFormatters.safeText(profile.displayName);
    if (nick.isNotEmpty && nick != display) return nick;
    if (display.isNotEmpty &&
        display != profile.firstName &&
        display != '${profile.firstName} ${profile.lastName}'.trim()) {
      return display;
    }
    return null;
  }

  Future<void> _pickPhoto(BuildContext context) async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (photo == null || !context.mounted) return;
    context.read<KidProfileBloc>().add(
      KidProfileUploadPhoto(path: photo.path, fileName: photo.name),
    );
  }

  Future<void> _editNickname(BuildContext context, String? nickname) async {
    final controller = TextEditingController(text: nickname ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tu apodo'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Ej: Josecito',
            helperText: 'Así te verán en tu wallet y tarjeta digital.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final displayName = controller.text;
    controller.dispose();
    if (saved != true || !context.mounted) return;
    context.read<KidProfileBloc>().add(KidProfileUpdateNickname(displayName));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidProfileBloc, KidProfileState>(
      listenWhen: (previous, current) => previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final notice = state.notice;
        if (notice == null || notice.isEmpty) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      },
      builder: (context, state) {
        final profile = state.profile;
        final loading =
            state.status == KidProfileStatus.initial ||
            state.status == KidProfileStatus.loading;
        final nickname = profile == null ? null : _nicknameOf(profile);
        return Scaffold(
          appBar: AppBar(title: const Text('Mi perfil')),
          body: RefreshIndicator(
            onRefresh: () async => context.read<KidProfileBloc>().add(
              const KidProfileStarted(),
            ),
            child: loading
                ? ListView(
                    padding: pagePaddingOf(context),
                    children: const [CiervoLoadingState(itemCount: 3)],
                  )
                : ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      if (state.errorMessage != null)
                        CiervoErrorState(
                          title: 'No pudimos cargar tu perfil',
                          description: state.errorMessage!,
                          onRetry: () => context.read<KidProfileBloc>().add(
                            const KidProfileStarted(),
                          ),
                        ),
                      if (profile != null) ...[
                        CiervoCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Stack(
                                    children: [
                                      CircleAvatar(
                                        radius: 36,
                                        backgroundImage:
                                            profile.photoUrl.isNotEmpty
                                            ? NetworkImage(profile.photoUrl)
                                            : null,
                                        child: profile.photoUrl.isEmpty
                                            ? Text(
                                                profile.firstName.isNotEmpty
                                                    ? profile.firstName[0]
                                                          .toUpperCase()
                                                    : 'K',
                                              )
                                            : null,
                                      ),
                                      Positioned(
                                        right: 0,
                                        bottom: 0,
                                        child: IconButton.filledTonal(
                                          icon: state.uploadingPhoto
                                              ? const SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                      ),
                                                )
                                              : const Icon(
                                                  Icons.camera_alt,
                                                  size: 18,
                                                ),
                                          onPressed: state.uploadingPhoto
                                              ? null
                                              : () => _pickPhoto(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          DisplayFormatters.safeDisplayName(
                                            nickname: profile.nickname,
                                            displayName: profile.displayName,
                                            firstName: profile.firstName,
                                            lastName: profile.lastName,
                                            username: profile.username,
                                            ciervoId: profile.ciervoUserCode,
                                            fallback: 'Menor',
                                          ),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(profile.roleLabel),
                                        if (profile.username.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            DisplayFormatters.formatUsername(
                                              profile.username,
                                            ),
                                          ),
                                        ],
                                        if (profile
                                            .ciervoUserCode
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(profile.ciervoUserCode),
                                        ],
                                        if (profile.familyName.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(profile.familyName),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              OutlinedButton.icon(
                                onPressed: state.savingNickname
                                    ? null
                                    : () => _editNickname(context, nickname),
                                icon: const Icon(Icons.edit_outlined),
                                label: Text(
                                  nickname == null
                                      ? 'Agregar apodo'
                                      : 'Cambiar apodo',
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (profile.guardians.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          CiervoCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mis tutores',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                ...profile.guardians.map(
                                  (guardian) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.family_restroom),
                                    title: Text(
                                      DisplayFormatters.identityLine(
                                        username: guardian.username,
                                        displayName: guardian.displayName,
                                        ciervoId: guardian.ciervoUserCode,
                                      ),
                                    ),
                                    subtitle: guardian.isPrimary
                                        ? const Text('Tutor principal')
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: AppSpacing.md),
                      CiervoButton(
                        label: 'Ver mi wallet',
                        icon: Icons.account_balance_wallet_outlined,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const KidWalletPage(),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      CiervoButton(
                        label: 'Registrar dispositivo NFC',
                        variant: CiervoButtonVariant.secondary,
                        icon: Icons.nfc,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                const KidNfcDeviceRegistrationPage(),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      CiervoButton(
                        label: 'Cerrar sesión',
                        variant: CiervoButtonVariant.secondary,
                        icon: Icons.logout,
                        onPressed: () => context.read<KidProfileBloc>().add(
                          const KidProfileLogout(),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
