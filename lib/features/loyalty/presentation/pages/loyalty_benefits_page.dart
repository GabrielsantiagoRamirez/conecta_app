import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/ciervo_share.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../../shared/identity/ciervo_session_identity_bloc.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../data/loyalty_repository.dart';
import '../bloc/loyalty_benefits_bloc.dart';
import 'loyalty_rewards_page.dart';
import 'loyalty_token_page.dart';

class LoyaltyBenefitsPage extends StatelessWidget {
  const LoyaltyBenefitsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final country = _loyaltyCountry();
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => LoyaltyBenefitsBloc(getIt<LoyaltyRepository>())
            ..add(LoyaltyBenefitsStarted(country)),
        ),
        BlocProvider(
          create: (_) => CiervoSessionIdentityBloc.create()
            ..add(const CiervoSessionIdentityLoad()),
        ),
      ],
      child: const _LoyaltyBenefitsView(),
    );
  }
}

class _LoyaltyBenefitsView extends StatelessWidget {
  const _LoyaltyBenefitsView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mis beneficios')),
      body: BlocBuilder<LoyaltyBenefitsBloc, LoyaltyBenefitsState>(
        builder: (context, state) {
          if (state.loading && state.wallet == null) {
            return const CiervoLoadingState(itemCount: 4);
          }
          if (state.errorMessage != null && state.wallet == null) {
            return CiervoErrorState(
              title: 'No pudimos cargar tus beneficios',
              description: state.errorMessage!,
              onRetry: () => context.read<LoyaltyBenefitsBloc>().add(
                LoyaltyBenefitsStarted(_loyaltyCountry()),
              ),
            );
          }
          final wallet = state.wallet;
          if (wallet == null) return const SizedBox.shrink();
          final money = wallet.currency;
          return RefreshIndicator(
            onRefresh: () {
              final bloc = context.read<LoyaltyBenefitsBloc>();
              final done = bloc.stream.firstWhere((next) => !next.loading);
              bloc.add(LoyaltyBenefitsStarted(_loyaltyCountry()));
              return done;
            },
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                const _CiervoIdCard(),
                const SizedBox(height: AppSpacing.md),
                CiervoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cashback por comercio',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        DisplayFormatters.formatMoney(
                          wallet.cashbackAvailable,
                          currency: money,
                        ),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'El cashback de un comercio solo se usa en ese comercio. No es saldo para otro lugar.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (wallet.tier.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text('Nivel: ${wallet.tier}'),
                      ],
                      Text('Puntos Ciervo: ${wallet.ciervoPoints}'),
                      Text(
                        'Bono Ciervo: ${DisplayFormatters.formatMoney(wallet.ciervoBonusAvailable, currency: money)}',
                      ),
                    ],
                  ),
                ),
                if (wallet.cashbackExpiringSoon > 0) ...[
                  const SizedBox(height: AppSpacing.md),
                  CiervoCard(
                    child: Text(
                      'Tienes ${DisplayFormatters.formatMoney(wallet.cashbackExpiringSoon, currency: money)} que vencen en 7 días o menos.',
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Por comercio',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (wallet.businesses.isEmpty)
                  const Text('Aún no tienes cashback en un comercio.')
                else
                  for (final business in wallet.businesses) ...[
                    CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            business.businessName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            'Cashback aquí: ${DisplayFormatters.formatMoney(business.cashbackAvailable, currency: money)}',
                          ),
                          if (business.cashbackExpiringSoon > 0)
                            Text(
                              'Vence pronto: ${DisplayFormatters.formatMoney(business.cashbackExpiringSoon, currency: money)}',
                            ),
                          Text('Puntos del comercio: ${business.merchantPoints}'),
                          if (business.tier.isNotEmpty)
                            Text('Nivel: ${business.tier}'),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              CiervoButton(
                                label: 'Usar en caja',
                                onPressed: business.cashbackAvailable <= 0
                                    ? null
                                    : () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => LoyaltyTokenPage(
                                            businessId: business.businessId,
                                            businessName: business.businessName,
                                            maxAmount: business.cashbackAvailable,
                                            purpose: 'confirm',
                                          ),
                                        ),
                                      ),
                              ),
                              CiervoButton(
                                label: 'Aportar a un amigo',
                                variant: CiervoButtonVariant.secondary,
                                onPressed: business.cashbackAvailable <= 0
                                    ? null
                                    : () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => LoyaltyTokenPage(
                                            businessId: business.businessId,
                                            businessName: business.businessName,
                                            maxAmount: business.cashbackAvailable,
                                            purpose: 'pool',
                                          ),
                                        ),
                                      ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => LoyaltyRewardsPage(
                                      businessId: business.businessId,
                                      businessName: business.businessName,
                                    ),
                                  ),
                                ),
                                child: const Text('Premios'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                const SizedBox(height: AppSpacing.lg),
                Text('Misiones', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                if (state.missions.isEmpty)
                  const Text('No hay misiones activas.')
                else
                  for (final mission in state.missions) ...[
                    CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(mission.name),
                          if (mission.description.isNotEmpty)
                            Text(mission.description),
                          const SizedBox(height: AppSpacing.xs),
                          LinearProgressIndicator(value: mission.fraction),
                          Text(
                            mission.completed
                                ? 'Completada'
                                : '${mission.progress} de ${mission.target}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                const SizedBox(height: AppSpacing.lg),
                Text('Canjes', style: Theme.of(context).textTheme.titleLarge),
                for (final item in wallet.redemptions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.rewardName),
                    subtitle: Text('${item.code} · ${item.status}'),
                    trailing: Text('${item.points} pts'),
                  ),
                const SizedBox(height: AppSpacing.lg),
                Text('Historial', style: Theme.of(context).textTheme.titleLarge),
                for (final entry in state.history)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.branchName),
                    subtitle: Text(
                      entry.status == 'reversed' ? 'Reversada' : 'Acreditada',
                    ),
                    trailing: Text(
                      '+${DisplayFormatters.formatMoney(entry.cashbackGranted, currency: money)}',
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CiervoIdCard extends StatelessWidget {
  const _CiervoIdCard();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CiervoSessionIdentityBloc, CiervoSessionIdentityState>(
      builder: (context, state) {
        final code = state.code ?? '';
        final username = state.username ?? '';
        if (code.isEmpty && username.isEmpty) return const SizedBox.shrink();
        final payload = state.qrPayload?.isNotEmpty == true
            ? state.qrPayload!
            : code;
        return CiervoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mi CIERVO ID',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                'El cajero te identifica con este código. En la caja solo ve tu nombre y la inicial del apellido.',
              ),
              const SizedBox(height: AppSpacing.sm),
              if (code.isNotEmpty) Text(code),
              if (username.isNotEmpty) Text('@$username'),
              if (payload.isNotEmpty)
                Center(
                  child: QrImageView(
                    data: payload,
                    size: 160,
                    backgroundColor: Colors.white,
                  ),
                ),
              TextButton(
                onPressed: () => CiervoShare.shareText(
                  [if (code.isNotEmpty) code, if (username.isNotEmpty) '@$username']
                      .join('\n'),
                  subject: 'CIERVO ID',
                ),
                child: const Text('Compartir'),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _loyaltyCountry() {
  final code = WidgetsBinding
      .instance
      .platformDispatcher
      .locale
      .countryCode
      ?.toUpperCase();
  return code == 'CL' ? 'CL' : 'CO';
}
