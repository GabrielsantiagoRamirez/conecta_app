import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/ciervo_page_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../exchange/data/exchange_rate_repository.dart';
import '../../../exchange/presentation/bloc/exchange_rate_banner_bloc.dart';

/// Muestra tasas COP→CLP/USD desde el API (sin hardcode).
class ExchangeRateBanner extends StatelessWidget {
  const ExchangeRateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ExchangeRateBannerBloc(getIt<ExchangeRateRepository>())
        ..add(const ExchangeRateBannerStarted()),
      child: const _ExchangeRateBannerView(),
    );
  }
}

class _ExchangeRateBannerView extends StatelessWidget {
  const _ExchangeRateBannerView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ExchangeRateBannerBloc, ExchangeRateBannerState>(
      builder: (context, state) {
        if (state.loading) {
          return const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.md),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        if (state.summary == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: CiervoCard(
            padding: CiervoPageLayout.compactCardPadding,
            child: Row(
              children: [
                Icon(
                  Icons.currency_exchange,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    state.summary!,
                    style: Theme.of(context).textTheme.bodySmall,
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
