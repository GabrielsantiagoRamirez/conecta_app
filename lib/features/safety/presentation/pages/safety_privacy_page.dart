import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/ciervo_legal_urls.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../identity/data/identity_trust_repository.dart';
import '../../domain/repositories/safety_repository.dart';
import '../bloc/safety_bloc.dart';
import 'blocked_users_page.dart';

class SafetyPrivacyPage extends StatelessWidget {
  const SafetyPrivacyPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => SafetyBloc(
      getIt<SafetyRepository>(),
      trust: getIt<IdentityTrustRepository>(),
    ),
    child: const _SafetyPrivacyView(),
  );
}

class _SafetyPrivacyView extends StatelessWidget {
  const _SafetyPrivacyView();

  @override
  Widget build(BuildContext context) =>
      BlocListener<SafetyBloc, SafetyState>(
        listenWhen: (previous, current) =>
            previous.noticeSeq != current.noticeSeq,
        listener: (context, state) {
          final notice = state.notice;
          if (notice == null) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(notice)));
        },
        child: Scaffold(
    appBar: AppBar(title: const Text('Seguridad y privacidad')),
    body: ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        CiervoCard(
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.block),
                title: const Text('Usuarios bloqueados'),
                subtitle: const Text(
                  'Gestiona personas que ocultaste de tu experiencia.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BlockedUsersPage(),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Reportes'),
                subtitle: const Text(
                  'Los reportes ayudan a moderar la comunidad CIERVO.',
                ),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.gavel_outlined),
                title: const Text('Apelar una restricción'),
                subtitle: const Text(
                  'Si tu cuenta quedó limitada, puedes pedir revisión.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openAppeal(context),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.manage_accounts_outlined),
                title: const Text('Solicitud de datos'),
                subtitle: const Text(
                  'Ejerce tus derechos sobre tu informacion personal.',
                ),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () =>
                    _openLegalUrl(context, CiervoLegalUrls.dataRequest),
              ),
            ],
          ),
        ),
      ],
    ),
      ),
  );
}

Future<void> _openAppeal(BuildContext context) async {
  final controller = TextEditingController();
  final submitted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Pedir revisión'),
      content: TextField(
        controller: controller,
        maxLines: 4,
        decoration: const InputDecoration(
          hintText: 'Cuéntanos por qué crees que la restricción no aplica.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Enviar'),
        ),
      ],
    ),
  );
  final message = controller.text.trim();
  controller.dispose();
  if (submitted != true || message.isEmpty || !context.mounted) return;
  context.read<SafetyBloc>().add(SafetyAppeal(message));
}

Future<void> _openLegalUrl(BuildContext context, String url) async {
  final opened = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
  );
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('No pudimos abrir $url')));
  }
}
