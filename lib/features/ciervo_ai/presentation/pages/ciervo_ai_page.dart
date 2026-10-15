import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../wallet/presentation/widgets/ciervo_digital_card.dart';
import '../../data/ciervo_ai_repository.dart';
import '../../domain/ciervo_ai_models.dart' hide CiervoAiCheckout;
import '../bloc/ciervo_ai_bloc.dart';
import '../ciervo_ai_actions.dart';

class CiervoAiPage extends StatelessWidget {
  const CiervoAiPage({this.city, super.key});

  final String? city;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          CiervoAiBloc(getIt<CiervoAiRepository>())
            ..add(const CiervoAiStarted()),
      child: _CiervoAiView(city: city),
    );
  }
}

class _CiervoAiView extends StatefulWidget {
  const _CiervoAiView({this.city});

  final String? city;

  @override
  State<_CiervoAiView> createState() => _CiervoAiViewState();
}

class _CiervoAiViewState extends State<_CiervoAiView>
    with WidgetsBindingObserver {
  final _controller = TextEditingController();
  int _seenNotice = 0;
  String? _launchedUrl;

  static const _agents = <String, String>{
    'core': 'General',
    'financial': 'Finanzas',
    'commercial': 'Comercio',
    'mobility': 'Movilidad',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<CiervoAiBloc>().add(const CiervoAiStarted(silent: true));
    }
  }

  void _send() {
    final text = _controller.text.trim();
    final bloc = context.read<CiervoAiBloc>();
    final access = bloc.state.access;
    if (text.isEmpty || bloc.state.sending || access == null) return;
    if (access.hasAccess) _controller.clear();
    bloc.add(CiervoAiSend(message: text, city: widget.city));
  }

  Future<void> _onState(CiervoAiState state) async {
    final url = state.checkoutUrl;
    if (url == null) {
      _launchedUrl = null;
    } else if (url != _launchedUrl) {
      _launchedUrl = url;
      final uri = Uri.tryParse(url);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
    if (!mounted || state.noticeSeq == _seenNotice) return;
    _seenNotice = state.noticeSeq;
    final notice = state.notice;
    if (notice == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CiervoAiBloc, CiervoAiState>(
      listenWhen: (previous, current) =>
          previous.noticeSeq != current.noticeSeq ||
          previous.checkoutUrl != current.checkoutUrl,
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        final status = state.access;
        final loading =
            state.status == CiervoAiStatusKind.initial ||
            state.status == CiervoAiStatusKind.loading;
        final failed =
            state.status == CiervoAiStatusKind.failure && status == null;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ciervo AI'),
            actions: [
              if (status != null && status.hasAccess)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.md),
                  child: Center(
                    child: Text(
                      '${status.tokensRemainingToday} tokens',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ),
            ],
          ),
          body: loading
              ? const Center(child: CircularProgressIndicator())
              : failed
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: CiervoErrorState(
                      title: 'No pudimos abrir Ciervo AI',
                      description: state.errorMessage ?? 'Intenta nuevamente.',
                      onRetry: () => context.read<CiervoAiBloc>().add(
                        const CiervoAiStarted(),
                      ),
                    ),
                  ),
                )
              : Column(
                  children: [
                    if (status != null && !status.hasAccess)
                      _PaywallBanner(
                        status: status,
                        loading: state.checkingOut,
                        onActivate: () => context.read<CiervoAiBloc>().add(
                          const CiervoAiCheckout(),
                        ),
                      )
                    else if (status != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.md,
                          0,
                        ),
                        child: Text(
                          'Hoy: ${status.tokensRemainingToday} de ${status.dailyTokenLimit} tokens. La IA propone; tú confirmas.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (final entry in _agents.entries)
                            ChoiceChip(
                              label: Text(entry.value),
                              selected: state.agent == entry.key,
                              onSelected: (_) => context
                                  .read<CiervoAiBloc>()
                                  .add(CiervoAiSetAgent(entry.key)),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: status == null || !status.hasAccess
                          ? _LockedPreview(teaser: status?.teaser ?? '')
                          : state.messages.isEmpty
                          ? const _EmptyChat()
                          : ListView.builder(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              itemCount: state.messages.length,
                              itemBuilder: (context, index) {
                                final message = state.messages[index];
                                return Align(
                                  alignment: message.isMine
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.only(
                                      bottom: AppSpacing.sm,
                                    ),
                                    padding: const EdgeInsets.all(
                                      AppSpacing.md,
                                    ),
                                    constraints: BoxConstraints(
                                      maxWidth:
                                          MediaQuery.sizeOf(context).width *
                                          .86,
                                    ),
                                    decoration: BoxDecoration(
                                      color: message.isMine
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.primaryContainer
                                          : Theme.of(context)
                                                .colorScheme
                                                .surfaceContainerHighest,
                                      borderRadius: AppRadii.card,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(message.text),
                                        if (!message.isMine) ...[
                                          const SizedBox(height: AppSpacing.sm),
                                          Text(
                                            'Ciervo AI no cobra ni reserva sola.',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                          ),
                                          if (message.actions.isNotEmpty)
                                            Wrap(
                                              spacing: 8,
                                              children: [
                                                for (final action
                                                    in message.actions)
                                                  TextButton(
                                                    onPressed: () =>
                                                        openCiervoAiProposedAction(
                                                          context,
                                                          action,
                                                        ),
                                                    child: Text(
                                                      'Confirmar: $action',
                                                    ),
                                                  ),
                                              ],
                                            )
                                          else
                                            Wrap(
                                              spacing: 8,
                                              children: [
                                                TextButton(
                                                  onPressed: () =>
                                                      openCiervoAiProposedAction(
                                                        context,
                                                        state.agent ==
                                                                'commercial'
                                                            ? 'marketplace'
                                                            : state.agent ==
                                                                  'mobility'
                                                            ? 'delivery'
                                                            : 'wallet',
                                                      ),
                                                  child: const Text(
                                                    'Confirmar en Ciervo',
                                                  ),
                                                ),
                                              ],
                                            ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _controller,
                                enabled: !state.sending,
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) => _send(),
                                decoration: InputDecoration(
                                  hintText: status?.hasAccess == true
                                      ? 'Pide un plan (cena, pago, movilidad…)'
                                      : 'Activa Ciervo AI para chatear',
                                ),
                              ),
                            ),
                            IconButton.filled(
                              onPressed: state.sending ? null : _send,
                              icon: state.sending
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _PaywallBanner extends StatelessWidget {
  const _PaywallBanner({
    required this.status,
    required this.loading,
    required this.onActivate,
  });

  final CiervoAiStatus status;
  final bool loading;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final local = status.localAmount > 0
        ? ' · ${status.localAmount.toStringAsFixed(0)} ${status.localCurrency}'
        : '';
    return Material(
      color: CiervoBrandColors.gold.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(status.teaser, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.sm),
            CiervoButton(
              label: loading
                  ? 'Abriendo Mercado Pago…'
                  : 'Activar con Mercado Pago — USD ${status.priceUsd.toStringAsFixed(0)}$local',
              icon: Icons.lock_open_outlined,
              onPressed: loading ? null : onActivate,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Acceso + renovación cada 30 días. 10.000 tokens al día.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _LockedPreview extends StatelessWidget {
  const _LockedPreview({required this.teaser});

  final String teaser;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(teaser.isEmpty ? 'Prueba Ciervo AI' : teaser),
        const SizedBox(height: AppSpacing.md),
        Opacity(
          opacity: 0.55,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _fakeBubble(
                context,
                'Quiero cenar el sábado y un auto de regreso.',
                mine: true,
              ),
              _fakeBubble(
                context,
                'Te armo un plan: reserva, pago y movilidad. Tú confirmas cada paso en Ciervo; yo no cobro ni reservo sola.',
                mine: false,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _fakeBubble(BuildContext context, String text, {required bool mine}) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: AppRadii.card,
        ),
        child: Text(text),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Text(
          'Cuéntame qué necesitas. Te propongo un plan y tú confirmas en wallet, marketplace o reservas.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}
