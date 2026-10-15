import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../bloc/profile_bloc.dart';

Future<void> showPhoneVerificationSheet(
  BuildContext context, {
  required String phone,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (ctx) {
      ProfileBloc? existing;
      try {
        existing = BlocProvider.of<ProfileBloc>(context, listen: false);
      } catch (_) {
        existing = null;
      }
      final sheet = Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.sm,
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.lg,
        ),
        child: _PhoneVerificationSheet(phone: phone),
      );
      if (existing != null) {
        return BlocProvider.value(value: existing, child: sheet);
      }
      return BlocProvider(
        create: (_) => ProfileBloc(
          getIt<ProfileRepository>(),
          getIt<WalletRepository>(),
        ),
        child: sheet,
      );
    },
  );
}

class _PhoneVerificationSheet extends StatefulWidget {
  const _PhoneVerificationSheet({required this.phone});

  final String phone;

  @override
  State<_PhoneVerificationSheet> createState() =>
      _PhoneVerificationSheetState();
}

class _PhoneVerificationSheetState extends State<_PhoneVerificationSheet> {
  bool _syncing = false;
  String? _message;
  bool _isSuccess = false;

  Future<void> _syncPhone() async {
    setState(() {
      _syncing = true;
      _message = null;
    });
    final bloc = context.read<ProfileBloc>();
    await bloc.run(ProfileConfirmPhone());
    if (!mounted) return;
    final next = bloc.state;
    setState(() => _syncing = false);
    if (next.phoneConfirmSuccess || next.profile?.phoneVerified == true) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Teléfono verificado correctamente.')),
      );
      return;
    }
    setState(() {
      _isSuccess = false;
      _message = next.phoneConfirmMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: CiervoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Verificar teléfono',
              style: textTheme.titleLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              widget.phone,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Si iniciaste sesión con código SMS, confirma aquí para marcar tu número como verificado.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            CiervoButton(
              label: _syncing ? 'Confirmando…' : 'Confirmar mi número',
              icon: Icons.verified_outlined,
              state: _syncing
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: _syncing ? null : _syncPhone,
            ),
            if (_message != null) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color:
                      (_isSuccess
                              ? colorScheme.primaryContainer
                              : colorScheme.errorContainer)
                          .withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _message!,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: _isSuccess
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
