import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/entities/kid_parental_rules.dart';
import '../../domain/repositories/family_payments_repository.dart';
import '../bloc/kid_payment_source_bloc.dart';

class KidPaymentSourcePage extends StatelessWidget {
  const KidPaymentSourcePage({
    required this.kidId,
    required this.kidName,
    super.key,
  });

  final String kidId;
  final String kidName;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          KidPaymentSourceBloc(getIt<FamilyPaymentsRepository>(), kidId)
            ..add(const KidPaymentSourceLoad()),
      child: _KidPaymentSourceView(kidName: kidName),
    );
  }
}

class _KidPaymentSourceView extends StatefulWidget {
  const _KidPaymentSourceView({required this.kidName});

  final String kidName;

  @override
  State<_KidPaymentSourceView> createState() => _KidPaymentSourceViewState();
}

class _KidPaymentSourceViewState extends State<_KidPaymentSourceView> {
  KidPaymentSource? _source;
  int _seenForm = 0;
  int _seenNotice = 0;

  void _onState(KidPaymentSourceState state) {
    if (state.formNonce != _seenForm &&
        state.status == KidPaymentSourceStatus.ready) {
      _seenForm = state.formNonce;
      _source = state.source;
    }
    if (state.noticeNonce != _seenNotice) {
      _seenNotice = state.noticeNonce;
      final notice = state.notice;
      if (notice != null && notice.isNotEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      }
    }
  }

  Future<void> _load() {
    final bloc = context.read<KidPaymentSourceBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status == KidPaymentSourceStatus.ready ||
          state.status == KidPaymentSourceStatus.failure,
    );
    bloc.add(const KidPaymentSourceLoad());
    return done;
  }

  KidPaymentSource _current(KidPaymentSourceState state) =>
      _source ?? state.source;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidPaymentSourceBloc, KidPaymentSourceState>(
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        final loading =
            state.status == KidPaymentSourceStatus.initial ||
            state.status == KidPaymentSourceStatus.loading;
        final source = _current(state);
        return Scaffold(
          appBar: AppBar(title: const Text('Fuente de pago')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 3),
                )
              : state.status == KidPaymentSourceStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar la fuente de pago',
                    description: state.errorMessage ?? '',
                    onRetry: _load,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: pagePaddingOf(context),
                    children: [
                      Text(
                        'Si ${widget.kidName} no tiene saldo, CIERVO puede usar tu tarjeta registrada.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      SwitchListTile(
                        title: const Text('Usar tarjeta principal'),
                        subtitle: const Text(
                          'Prioriza la tarjeta marcada como principal.',
                        ),
                        value: source.usePrimaryCard,
                        onChanged: (value) => setState(
                          () => _source = KidPaymentSource(
                            cardId: value ? null : source.cardId,
                            mode: source.mode,
                            usePrimaryCard: value,
                          ),
                        ),
                      ),
                      if (!source.usePrimaryCard) ...[
                        const SizedBox(height: AppSpacing.sm),
                        ...state.cards.map(
                          (card) => RadioListTile<String>(
                            value: card.id,
                            groupValue: source.cardId,
                            onChanged: (value) => setState(
                              () => _source = KidPaymentSource(
                                cardId: value,
                                mode: source.mode,
                                usePrimaryCard: false,
                              ),
                            ),
                            title: Text(
                              card.alias.isNotEmpty
                                  ? card.alias
                                  : card.maskedNumber,
                            ),
                            subtitle: Text(
                              '${card.brand} · ${card.maskedNumber}',
                            ),
                          ),
                        ),
                      ],
                      const Divider(height: 32),
                      Text(
                        'Modo',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      RadioListTile<KidPaymentApprovalMode>(
                        value: KidPaymentApprovalMode.autoApproval,
                        groupValue: source.mode,
                        onChanged: (value) => setState(
                          () => _source = KidPaymentSource(
                            cardId: source.cardId,
                            mode: value!,
                            usePrimaryCard: source.usePrimaryCard,
                          ),
                        ),
                        title: const Text('Aprobación automática'),
                      ),
                      RadioListTile<KidPaymentApprovalMode>(
                        value: KidPaymentApprovalMode.manualApproval,
                        groupValue: source.mode,
                        onChanged: (value) => setState(
                          () => _source = KidPaymentSource(
                            cardId: source.cardId,
                            mode: value!,
                            usePrimaryCard: source.usePrimaryCard,
                          ),
                        ),
                        title: const Text('Requiere aprobación del tutor'),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      CiervoButton(
                        label: state.saving ? 'Guardando...' : 'Guardar',
                        icon: Icons.save_outlined,
                        state: state.saving
                            ? CiervoButtonState.loading
                            : CiervoButtonState.normal,
                        onPressed: state.saving
                            ? null
                            : () => context.read<KidPaymentSourceBloc>().add(
                                KidPaymentSourceSaveRequested(source),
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
