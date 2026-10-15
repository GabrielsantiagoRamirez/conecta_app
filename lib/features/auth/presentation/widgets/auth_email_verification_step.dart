import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/input_validators.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../cubit/auth_state.dart';
import 'email_verification_info_dialog.dart';

/// Verificación de correo durante login/registro (sin sesión activa).
class AuthEmailVerificationStep extends StatefulWidget {
  const AuthEmailVerificationStep({
    required this.email,
    required this.onVerified,
    required this.onLoginInstead,
    required this.onChangeEmail,
    super.key,
  });

  final String email;
  final VoidCallback onVerified;
  final VoidCallback onLoginInstead;
  final VoidCallback onChangeEmail;

  @override
  State<AuthEmailVerificationStep> createState() =>
      _AuthEmailVerificationStepState();
}

class _AuthEmailVerificationStepState extends State<AuthEmailVerificationStep> {
  final _codeController = TextEditingController();
  bool _sending = false;
  bool _verifying = false;
  bool _codeSent = false;
  String? _message;
  bool _isSuccess = false;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;
  bool _infoModalShown = false;

  @override
  void dispose() {
    _codeController.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startResendCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown -= 1);
      }
    });
  }

  Future<({bool success, String? errorMessage})> _resendBackendCode() async {
    if (_resendCooldown > 0) {
      return (
        success: false,
        errorMessage: 'Espera ${_resendCooldown}s antes de reenviar el correo.',
      );
    }

    final email = widget.email.trim();
    final next = await _dispatchEmail(AuthSendEmailVerification(email));
    if (next == null) return (success: false, errorMessage: null);
    if (next.emailSuccess) {
      _startResendCooldown();
      return (success: true, errorMessage: null);
    }
    final message = next.emailMessage ?? 'No pudimos enviar el correo.';
    final lower = message.toLowerCase();
    if (lower.contains('demasiados') || lower.contains('429')) {
      return (
        success: false,
        errorMessage:
            'Has solicitado varios correos en poco tiempo. '
            'Intenta nuevamente más tarde.',
      );
    }
    return (success: false, errorMessage: message);
  }

  Future<AuthState?> _dispatchEmail(AuthEvent event) async {
    final bloc = context.read<AuthBloc>();
    final before = bloc.state.emailSeq;
    bloc.add(event);
    final next = await bloc.stream.firstWhere((state) => state.emailSeq != before);
    if (!mounted) return null;
    return next;
  }

  Future<void> _showVerificationInfoModalIfNeeded() async {
    if (_infoModalShown || !mounted) return;
    _infoModalShown = true;
    await showEmailVerificationInfoDialog(
      context,
      email: widget.email.trim(),
      onResend: _resendBackendCode,
    );
  }

  Future<void> _sendCode() async {
    final email = widget.email.trim();
    final emailError = InputValidators.email(email);
    if (emailError != null) {
      setState(() {
        _message = emailError;
        _isSuccess = false;
      });
      return;
    }
    setState(() {
      _sending = true;
      _message = null;
    });
    final next = await _dispatchEmail(AuthSendEmailVerification(email));
    if (!mounted || next == null) return;
    var sent = false;
    setState(() {
      _sending = false;
      sent = next.emailSuccess;
      _codeSent = next.emailCodeSent || _codeSent;
      _isSuccess = next.emailSuccess;
      _message = next.emailMessage;
    });
    if (next.emailSuccess) _startResendCooldown();
    if (sent) {
      await _showVerificationInfoModalIfNeeded();
    }
  }

  Future<void> _verifyCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _message = 'Ingresa el código que recibiste.';
        _isSuccess = false;
      });
      return;
    }
    setState(() {
      _verifying = true;
      _message = null;
    });
    final next = await _dispatchEmail(
      AuthVerifyEmailCode(email: widget.email.trim(), code: code),
    );
    if (!mounted || next == null) return;
    var verified = false;
    setState(() {
      _verifying = false;
      verified = next.emailVerified;
      _isSuccess = next.emailSuccess;
      _message = next.emailMessage;
    });
    if (verified) widget.onVerified();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return CiervoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Verificar correo',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Cambiar correo',
                onPressed: widget.onChangeEmail,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          Text(widget.email, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Este correo ya está registrado pero aún no está verificado. '
            'Confírmalo con el código o inicia sesión si ya lo verificaste.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          CiervoButton(
            label: _sending ? 'Enviando…' : 'Enviar código',
            icon: Icons.mail_outline,
            state: _sending
                ? CiervoButtonState.loading
                : CiervoButtonState.normal,
            onPressed: _sending ? null : _sendCode,
          ),
          if (_codeSent) ...[
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Código de verificación',
                prefixIcon: Icon(Icons.pin_outlined),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            CiervoButton(
              label: _verifying ? 'Verificando…' : 'Confirmar código',
              icon: Icons.verified_outlined,
              state: _verifying
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: _verifying ? null : _verifyCode,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: widget.onLoginInstead,
            icon: const Icon(Icons.login),
            label: const Text('Iniciar sesión con contraseña'),
          ),
          if (_message != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _isSuccess ? colorScheme.primary : colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
