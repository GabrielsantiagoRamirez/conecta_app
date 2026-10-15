import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../data/loyalty_repository.dart';
import '../bloc/loyalty_rewards_bloc.dart';

class LoyaltyRewardsPage extends StatelessWidget {
  const LoyaltyRewardsPage({
    required this.businessId,
    required this.businessName,
    super.key,
  });

  final int businessId;
  final String businessName;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoyaltyRewardsBloc(getIt<LoyaltyRepository>())
        ..add(LoyaltyRewardsStarted(businessId)),
      child: _LoyaltyRewardsView(businessName: businessName),
    );
  }
}

class _LoyaltyRewardsView extends StatelessWidget {
  const _LoyaltyRewardsView({required this.businessName});

  final String businessName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Premios · $businessName')),
      body: BlocConsumer<LoyaltyRewardsBloc, LoyaltyRewardsState>(
        listenWhen: (previous, current) =>
            previous.code != current.code ||
            previous.errorMessage != current.errorMessage,
        listener: (context, state) {
          final message = state.code == null
              ? state.errorMessage
              : 'Presenta este código en el comercio: ${state.code}';
          if (message == null || message.isEmpty) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message)),
          );
        },
        builder: (context, state) {
          if (state.loading && state.rewards.isEmpty) {
            return const CiervoLoadingState(itemCount: 3);
          }
          if (state.errorMessage != null && state.rewards.isEmpty) {
            return CiervoErrorState(
              title: 'No pudimos cargar los premios',
              description: state.errorMessage!,
            );
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (state.code != null)
                Text('Código para el comercio: ${state.code}'),
              for (final reward in state.rewards)
                ListTile(
                  title: Text(reward.name),
                  subtitle: Text(
                    [
                      '${reward.points} puntos',
                      if (reward.description.isNotEmpty) reward.description,
                    ].join(' · '),
                  ),
                  trailing: FilledButton(
                    onPressed: state.redeeming
                        ? null
                        : () => context.read<LoyaltyRewardsBloc>().add(
                            LoyaltyRewardRedeem(reward.id),
                          ),
                    child: const Text('Canjear'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
