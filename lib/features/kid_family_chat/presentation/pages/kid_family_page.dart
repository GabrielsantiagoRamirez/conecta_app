import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../family_chat/presentation/pages/family_conversation_page.dart';
import '../../../kid_me/data/kid_me_repository.dart';
import '../bloc/kid_family_bloc.dart';

class KidFamilyPage extends StatelessWidget {
  const KidFamilyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          KidFamilyBloc(getIt<KidMeRepository>())..add(const KidFamilyStarted()),
      child: const _KidFamilyView(),
    );
  }
}

class _KidFamilyView extends StatelessWidget {
  const _KidFamilyView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidFamilyBloc, KidFamilyState>(
      listenWhen: (previous, current) =>
          previous.conversation != current.conversation ||
          previous.noticeSeq != current.noticeSeq,
      listener: (context, state) {
        final conversation = state.conversation;
        if (conversation != null &&
            state.status == KidFamilyStatus.ready) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => FamilyConversationPage(conversation: conversation),
            ),
          );
        }
        final notice = state.notice;
        if (notice != null && previousNotice(state)) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(notice)));
        }
      },
      builder: (context, state) {
        final loading = state.status == KidFamilyStatus.loading ||
            state.status == KidFamilyStatus.initial;
        return Scaffold(
          appBar: AppBar(title: const Text('Mi familia')),
          body: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (state.errorMessage != null) ...[
                        Text(state.errorMessage!, textAlign: TextAlign.center),
                        const SizedBox(height: AppSpacing.md),
                        CiervoButton(
                          label: 'Reintentar',
                          onPressed: () => context.read<KidFamilyBloc>().add(
                            const KidFamilyStarted(),
                          ),
                        ),
                      ] else ...[
                        CiervoCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text('Abriendo chat familiar...'),
                              const SizedBox(height: AppSpacing.md),
                              CiervoButton(
                                label: 'Compartir ubicación',
                                icon: Icons.location_on_outlined,
                                onPressed: () => context
                                    .read<KidFamilyBloc>()
                                    .add(const KidFamilyShareLocation()),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        );
      },
    );
  }
}

bool previousNotice(KidFamilyState state) => state.noticeSeq > 0;
