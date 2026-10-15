import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/firebase/firebase_auth_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../bloc/kid_auth_bloc.dart';

class KidLoginPage extends StatelessWidget {
  const KidLoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          KidAuthBloc(getIt<KidsAuthRepository>())..add(const KidAuthStarted()),
      child: const _KidLoginView(),
    );
  }
}

class _KidLoginView extends StatefulWidget {
  const _KidLoginView();

  @override
  State<_KidLoginView> createState() => _KidLoginViewState();
}

class _KidLoginViewState extends State<_KidLoginView> {
  final _username = TextEditingController();
  final _pin = TextEditingController();
  bool _obscurePin = true;

  @override
  void dispose() {
    _username.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _submit() {
    final username = _username.text.trim();
    final pin = _pin.text.trim();
    if (username.isEmpty ||
        username.length > 50 ||
        pin.length < 4 ||
        pin.length > 12) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Revisa el usuario y usa un PIN de 4 a 12 dígitos.'),
        ),
      );
      return;
    }
    context.read<KidAuthBloc>().add(
      KidAuthLoginPin(username: username, pin: pin),
    );
  }

  Future<void> _submitFirebase() async {
    final firebase = getIt<FirebaseAuthService>();
    final credentials = firebase.currentUser == null
        ? await _firebaseCredentials()
        : null;
    if (firebase.currentUser == null && credentials == null) return;
    if (!mounted) return;
    context.read<KidAuthBloc>().add(
      KidAuthLoginFirebase(email: credentials?.$1, password: credentials?.$2),
    );
  }

  Future<(String, String)?> _firebaseCredentials() async {
    final email = TextEditingController();
    final password = TextEditingController();
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Firebase Kids'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Correo aprobado'),
            ),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Contraseña'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final value = (email.text.trim(), password.text);
              if (value.$1.isNotEmpty && value.$2.isNotEmpty) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    email.dispose();
    password.dispose();
    return result;
  }

  Future<void> _showDeviceRegistrationInfo(KidDeviceRegistrationNotice notice) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.phonelink_lock_outlined),
        title: const Text('Aprobación del tutor necesaria'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(notice.message),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'Comparte estos datos con tu tutor para que registre y apruebe exactamente este dispositivo:',
            ),
            const SizedBox(height: AppSpacing.sm),
            SelectableText(notice.registrationText),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: notice.registrationText),
              );
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Datos del dispositivo copiados.'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copiar datos'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidAuthBloc, KidAuthState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        if (state.status == KidAuthStatus.authenticated) {
          context.go(AppRoutes.root);
          return;
        }
        final device = state.deviceRegistration;
        if (device != null) {
          _showDeviceRegistrationInfo(device);
          return;
        }
        final message = state.errorMessage;
        if (message != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        final loading = state.submitting;
        return Scaffold(
          appBar: AppBar(title: const Text('Soy hijo/a')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                CiervoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Ingresa con tu cuenta Kids',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Usa el usuario y PIN que te dio tu tutor.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextField(
                        controller: _username,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Usuario',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _pin,
                        obscureText: _obscurePin,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'PIN',
                          prefixIcon: const Icon(Icons.pin_outlined),
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _obscurePin = !_obscurePin),
                            icon: Icon(
                              _obscurePin
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      CiervoButton(
                        label: loading ? 'Ingresando' : 'Entrar',
                        icon: Icons.login,
                        state: loading
                            ? CiervoButtonState.loading
                            : CiervoButtonState.normal,
                        onPressed: loading ? null : _submit,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      CiervoButton(
                        label: 'Entrar con Firebase Kids',
                        icon: Icons.verified_user_outlined,
                        variant: CiervoButtonVariant.secondary,
                        onPressed: loading ? null : _submitFirebase,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'La cuenta y el dispositivo Kids deben ser registrados y aprobados por el tutor principal.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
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
