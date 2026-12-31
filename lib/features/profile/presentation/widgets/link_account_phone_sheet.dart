import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/firebase/phone_country.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../../wallet/domain/repositories/wallet_repository.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';

Future<bool> showLinkAccountPhoneSheet(
  BuildContext context, {
  required String countryCode,
  String? currentPhone,
  bool verifyOnly = false,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.sm,
        bottom: MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.lg,
      ),
      child: BlocProvider(
        create: (_) => ProfileBloc(
          getIt<ProfileRepository>(),
          getIt<WalletRepository>(),
        ),
        child: _LinkAccountPhoneSheet(
          countryCode: countryCode,
          currentPhone: currentPhone,
          verifyOnly: verifyOnly,
        ),
      ),
    ),
  );
  return saved == true;
}

class _LinkAccountPhoneSheet extends StatefulWidget {
  const _LinkAccountPhoneSheet({
    required this.countryCode,
    this.currentPhone,
    this.verifyOnly = false,
  });

  final String countryCode;
  final String? currentPhone;
  final bool verifyOnly;

  @override
  State<_LinkAccountPhoneSheet> createState() => _LinkAccountPhoneSheetState();
}

class _LinkAccountPhoneSheetState extends State<_LinkAccountPhoneSheet> {
  late String _countryCode = widget.countryCode.trim().isEmpty
      ? 'CO'
      : widget.countryCode.trim().toUpperCase();
  late final TextEditingController _phoneController;
  final _smsController = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _verificationId;

  @override
  void initState() {
    super.initState();
    final existing = widget.currentPhone ?? '';
    final national = PhoneCountry.nationalDigits(
      countryCode: _countryCode,
      rawInput: existing,
    );
    _phoneController = TextEditingController(text: national);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _smsController.dispose();
    super.dispose();
  }

  String get _e164 => PhoneCountry.toE164(
    countryCode: _countryCode,
    nationalNumber: _phoneController.text,
  );

  void _save() {
    context.read<ProfileBloc>().add(
      ProfileLinkPhoneSave(phone: _e164, countryCode: _countryCode),
    );
  }

  void _sendSms() {
    context.read<ProfileBloc>().add(
      ProfileSendLinkPhoneSms(phone: _e164, countryCode: _countryCode),
    );
  }

  void _confirmSms() {
    final verificationId = _verificationId;
    final code = _smsController.text.trim();
    if (verificationId == null || code.length < 6) {
      setState(() => _error = 'Ingresa el código de 6 dígitos.');
      return;
    }
    context.read<ProfileBloc>().add(
      ProfileConfirmLinkPhoneSms(
        phone: _e164,
        countryCode: _countryCode,
        verificationId: verificationId,
        smsCode: code,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final waitingSms = _verificationId != null;
    return BlocListener<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state.linkPhoneSaved) {
          Navigator.pop(context, true);
          return;
        }
        setState(() {
          _busy = state.linkPhoneBusy;
          _error = state.linkPhoneError;
          _verificationId = state.linkPhoneVerificationId ?? _verificationId;
        });
      },
      child: SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.verifyOnly ? 'Verificar con SMS' : 'Vincular teléfono',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            waitingSms
                ? 'Te enviamos un código a ${PhoneCountry.formatForDisplay(_e164)}.'
                : 'Guarda el número en tu cuenta Trans Conecta. Así los pagos NFC no fallan por teléfono vacío.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          if (!waitingSms) ...[
            DropdownButtonFormField<String>(
              value: _countryCode,
              decoration: const InputDecoration(labelText: 'País'),
              items: PhoneCountry.options
                  .map(
                    (option) => DropdownMenuItem(
                      value: option.countryCode,
                      child: Text(
                        '${option.flag} ${option.label} (${option.dialCode})',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: widget.verifyOnly
                  ? null
                  : (value) {
                      if (value == null) return;
                      setState(() => _countryCode = value);
                    },
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _phoneController,
              enabled: !widget.verifyOnly,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Celular',
                hintText: '954054176',
              ),
            ),
          ] else
            TextField(
              controller: _smsController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'Código SMS'),
            ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (!waitingSms) ...[
            if (!widget.verifyOnly) ...[
              CiervoButton(
                label: _busy ? 'Guardando' : 'Confirmar teléfono',
                icon: Icons.phone_iphone_outlined,
                state: _busy
                    ? CiervoButtonState.loading
                    : CiervoButtonState.normal,
                onPressed: _busy
                    ? null
                    : () {
                        if (_phoneController.text.trim().isEmpty) {
                          setState(() => _error = 'Escribe tu celular.');
                          return;
                        }
                        _save();
                      },
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            CiervoButton(
              label: 'Verificar con SMS',
              icon: Icons.sms_outlined,
              variant: widget.verifyOnly
                  ? CiervoButtonVariant.primary
                  : CiervoButtonVariant.secondary,
              state: _busy
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: _busy
                  ? null
                  : () {
                      if (_phoneController.text.trim().isEmpty) {
                        setState(() => _error = 'Escribe tu celular.');
                        return;
                      }
                      _sendSms();
                    },
            ),
          ] else
            CiervoButton(
              label: _busy ? 'Verificando' : 'Confirmar código',
              icon: Icons.verified_outlined,
              state: _busy
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: _busy ? null : _confirmSms,
            ),
        ],
      ),
    ),
    );
  }
}
