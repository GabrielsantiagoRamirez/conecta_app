import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../wallet/presentation/widgets/ciervo_digital_card.dart';
import '../../data/ciervo_ai_repository.dart';
import '../bloc/ciervo_ai_bloc.dart';

class CiervoAiHomeCard extends StatelessWidget {
  const CiervoAiHomeCard({this.city, super.key});

  final String? city;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          CiervoAiBloc(getIt<CiervoAiRepository>())
            ..add(const CiervoAiStarted()),
      child: _CiervoAiHomeCardView(city: city),
    );
  }
}

class _CiervoAiHomeCardView extends StatelessWidget {
  const _CiervoAiHomeCardView({this.city});

  final String? city;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CiervoAiBloc, CiervoAiState>(
      builder: (context, state) {
        final access = state.access;
        final teaser =
            access?.teaser ??
            'Ciervo AI organiza finanzas, comercio y movilidad.';
        final hasAccess = access?.hasAccess == true;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadii.card,
            onTap: () => context.push('/ai', extra: city),
            child: Ink(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: AppRadii.card,
                border: Border.all(
                  color: CiervoBrandColors.gold.withValues(alpha: 0.55),
                ),
                color: CiervoBrandColors.gold.withValues(alpha: 0.12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: CiervoBrandColors.gold),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ciervo AI',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          hasAccess
                              ? 'Te quedan ${access!.tokensRemainingToday} tokens hoy'
                              : teaser,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    hasAccess ? Icons.chevron_right : Icons.lock_outline,
                    color: CiervoBrandColors.gold,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
