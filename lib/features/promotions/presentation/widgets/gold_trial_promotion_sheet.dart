import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/ciervo_legal_urls.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../data/promotions_repository.dart';
import '../bloc/gold_trial_bloc.dart';

/// Muestra la promoción Gold 60 días si el usuario es elegible y no la ha visto.
Future<void> showGoldTrialPromotionIfEligible(BuildContext context) async {
  final bloc = GoldTrialBloc.create()..add(const GoldTrialCheck());
  final ready = await bloc.stream.firstWhere((state) => state.checked);
  if (!context.mounted) {
    await bloc.close();
    return;
  }
  final promotion = ready.promotion;
  if (!ready.eligible || promotion == null) {
    await bloc.close();
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.background,
    builder: (ctx) => BlocProvider.value(
      value: bloc,
      child: _GoldTrialPromotionSheet(promotion: promotion),
    ),
  );
  await bloc.close();
}

class _GoldTrialPromotionSheet extends StatefulWidget {
  const _GoldTrialPromotionSheet({required this.promotion});

  final CurrentPromotion promotion;

  @override
  State<_GoldTrialPromotionSheet> createState() =>
      _GoldTrialPromotionSheetState();
}

class _GoldTrialPromotionSheetState extends State<_GoldTrialPromotionSheet> {
  bool _acceptedTerms = false;

  void _claim() {
    if (!_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debes aceptar los términos para continuar.'),
        ),
      );
      return;
    }
    context.read<GoldTrialBloc>().add(const GoldTrialClaim());
  }

  void _dismiss() {
    context.read<GoldTrialBloc>().add(const GoldTrialDismiss());
  }

  @override
  Widget build(BuildContext context) {
    final promo = widget.promotion;
    final termsUrl = promo.termsUrl ?? CiervoLegalUrls.terms;
    return BlocListener<GoldTrialBloc, GoldTrialState>(
      listenWhen: (previous, next) => previous.noticeSeq != next.noticeSeq,
      listener: (context, state) {
        if (state.claimedMessage != null) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.claimedMessage!)),
          );
          return;
        }
        if (state.dismissed) {
          Navigator.pop(context);
          return;
        }
        final notice = state.notice;
        if (notice != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(notice)));
        }
      },
      child: Builder(
        builder: (context) {
          final claiming = context.watch<GoldTrialBloc>().state.claiming;
          return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              promo.title,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: AppColors.primary),
              textAlign: TextAlign.center,
            ),
            if (promo.slotsRemaining != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Quedan ${promo.slotsRemaining} cupos',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(
              promo.description.isNotEmpty
                  ? promo.description
                  : 'Las primeras 200 personas reciben Plan Gold gratis por 60 días. '
                        'Después de ese periodo podrán continuar con su plan pagando la suscripción correspondiente.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Al continuar aceptas los términos y condiciones de la promoción.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _acceptedTerms,
              onChanged: claiming
                  ? null
                  : (value) => setState(() => _acceptedTerms = value == true),
              title: const Text('Acepto los términos de la promoción'),
              subtitle: GestureDetector(
                onTap: () => launchUrl(
                  Uri.parse(termsUrl),
                  mode: LaunchMode.externalApplication,
                ),
                child: Text(
                  'Ver términos y condiciones',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            CiervoButton(
              label: claiming ? 'Activando...' : 'Activar Plan Gold',
              icon: Icons.workspace_premium_outlined,
              state: claiming
                  ? CiervoButtonState.loading
                  : CiervoButtonState.normal,
              onPressed: claiming ? null : _claim,
            ),
            TextButton(
              onPressed: claiming ? null : _dismiss,
              child: const Text('Ahora no'),
            ),
          ],
        ),
      ),
    );
        },
      ),
    );
  }
}
