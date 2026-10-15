import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/ciervo_page_layout.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/display_labels.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../domain/repositories/family_payments_repository.dart';
import '../bloc/family_payment_history_bloc.dart';
import 'family_payment_detail_page.dart';

class ParentPaymentHistoryPage extends StatelessWidget {
  const ParentPaymentHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ParentPaymentHistoryBloc(getIt<FamilyPaymentsRepository>())
            ..add(const ParentPaymentHistoryLoad()),
      child: const _ParentPaymentHistoryView(),
    );
  }
}

class _ParentPaymentHistoryView extends StatefulWidget {
  const _ParentPaymentHistoryView();

  @override
  State<_ParentPaymentHistoryView> createState() =>
      _ParentPaymentHistoryViewState();
}

class _ParentPaymentHistoryViewState extends State<_ParentPaymentHistoryView> {
  final _merchantController = TextEditingController();
  DateTimeRange? _range;
  String? _status;

  @override
  void dispose() {
    _merchantController.dispose();
    super.dispose();
  }

  Future<void> _load() {
    final bloc = context.read<ParentPaymentHistoryBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status == ParentPaymentHistoryStatus.ready ||
          state.status == ParentPaymentHistoryStatus.failure,
    );
    bloc.add(
      ParentPaymentHistoryLoad(
        from: _range?.start,
        to: _range?.end,
        status: _status,
        merchantQuery: _merchantController.text.trim(),
      ),
    );
    return done;
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null || !mounted) return;
    setState(() => _range = picked);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ParentPaymentHistoryBloc, ParentPaymentHistoryState>(
      builder: (context, state) {
        final loading =
            state.status == ParentPaymentHistoryStatus.initial ||
            state.status == ParentPaymentHistoryStatus.loading;
        final payments = state.payments;
        return Scaffold(
          appBar: AppBar(title: const Text('Historial familiar')),
          body: Column(
            children: [
              Padding(
                padding: pagePaddingOf(context).copyWith(bottom: AppSpacing.sm),
                child: CiervoCard(
                  padding: CiervoPageLayout.compactCardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _merchantController,
                        decoration: InputDecoration(
                          hintText: 'Buscar comercio',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.search),
                            onPressed: _load,
                          ),
                        ),
                        onSubmitted: (_) => _load(),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: 8,
                        children: [
                          ActionChip(
                            label: Text(
                              _range == null
                                  ? 'Fecha'
                                  : '${_range!.start.day}/${_range!.start.month} - ${_range!.end.day}/${_range!.end.month}',
                            ),
                            onPressed: _pickRange,
                          ),
                          ActionChip(
                            label: Text(_status ?? 'Estado'),
                            onPressed: () async {
                              final value = await showModalBottomSheet<String>(
                                context: context,
                                builder: (context) => SafeArea(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        title: const Text('Todos'),
                                        onTap: () => Navigator.pop(context),
                                      ),
                                      ListTile(
                                        title: const Text('Completados'),
                                        onTap: () =>
                                            Navigator.pop(context, 'completed'),
                                      ),
                                      ListTile(
                                        title: const Text('Pendientes'),
                                        onTap: () =>
                                            Navigator.pop(context, 'pending'),
                                      ),
                                      ListTile(
                                        title: const Text('Rechazados'),
                                        onTap: () =>
                                            Navigator.pop(context, 'rejected'),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              if (!mounted) return;
                              setState(() => _status = value);
                              await _load();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: loading
                      ? const Padding(
                          padding: EdgeInsets.all(AppSpacing.lg),
                          child: CiervoLoadingState(itemCount: 4),
                        )
                      : state.status == ParentPaymentHistoryStatus.failure
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            Padding(
                              padding: pagePaddingOf(context),
                              child: CiervoErrorState(
                                title: 'No pudimos cargar el historial',
                                description: state.errorMessage ?? '',
                                onRetry: _load,
                              ),
                            ),
                          ],
                        )
                      : payments.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: pagePaddingOf(context),
                          children: const [
                            CiervoEmptyState(
                              title: 'Sin pagos registrados',
                              description:
                                  'Los pagos familiares aparecerán aquí.',
                              icon: Icons.receipt_long_outlined,
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: pagePaddingOf(context),
                          itemCount: payments.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: CiervoPageLayout.cardGap),
                          itemBuilder: (context, index) {
                            final payment = payments[index];
                            return CiervoCard(
                              padding: CiervoPageLayout.compactCardPadding,
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(payment.merchantName),
                                subtitle: Text(
                                  '${payment.kidName ?? 'Menor'} · ${DisplayLabels.familyFundingSource(payment.fundingSource)}',
                                ),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${payment.currency} ${payment.amount.toStringAsFixed(0)}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    Text(
                                      DisplayLabels.familyPaymentStatus(
                                        payment.status,
                                      ),
                                    ),
                                  ],
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => FamilyPaymentDetailPage(
                                      paymentId: payment.id,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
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

class KidPaymentHistoryPage extends StatelessWidget {
  const KidPaymentHistoryPage({required this.kidId, super.key});

  final String kidId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          KidPaymentHistoryBloc(getIt<FamilyPaymentsRepository>(), kidId)
            ..add(const KidPaymentHistoryLoad()),
      child: const _KidPaymentHistoryView(),
    );
  }
}

class _KidPaymentHistoryView extends StatelessWidget {
  const _KidPaymentHistoryView();

  Future<void> _load(BuildContext context) {
    final bloc = context.read<KidPaymentHistoryBloc>();
    final done = bloc.stream.firstWhere(
      (state) =>
          state.status == KidPaymentHistoryStatus.ready ||
          state.status == KidPaymentHistoryStatus.failure,
    );
    bloc.add(const KidPaymentHistoryLoad());
    return done;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<KidPaymentHistoryBloc, KidPaymentHistoryState>(
      builder: (context, state) {
        final loading =
            state.status == KidPaymentHistoryStatus.initial ||
            state.status == KidPaymentHistoryStatus.loading;
        final payments = state.payments;
        return Scaffold(
          appBar: AppBar(title: const Text('Historial de pagos')),
          body: RefreshIndicator(
            onRefresh: () => _load(context),
            child: loading
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: CiervoLoadingState(itemCount: 4),
                  )
                : state.status == KidPaymentHistoryStatus.failure
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      Padding(
                        padding: pagePaddingOf(context),
                        child: CiervoErrorState(
                          title: 'No pudimos cargar el historial',
                          description: state.errorMessage ?? '',
                          onRetry: () => _load(context),
                        ),
                      ),
                    ],
                  )
                : payments.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      CiervoEmptyState(
                        title: 'Sin pagos',
                        description: 'Tus pagos aparecerán aquí.',
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: pagePaddingOf(context),
                    itemCount: payments.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final payment = payments[index];
                      return CiervoCard(
                        child: ListTile(
                          title: Text(payment.merchantName),
                          subtitle: Text(
                            DisplayLabels.familyPaymentStatus(payment.status),
                          ),
                          trailing: Text(
                            '${payment.currency} ${payment.amount.toStringAsFixed(0)}',
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FamilyPaymentDetailPage(
                                paymentId: payment.id,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}
