import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_button.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_error_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../kids/domain/repositories/kids_repository.dart';
import '../../domain/entities/kid_parental_rules.dart';
import '../../domain/repositories/family_payments_repository.dart';
import '../bloc/kid_merchant_rules_bloc.dart';

class KidMerchantRulesPage extends StatelessWidget {
  const KidMerchantRulesPage({required this.kidId, super.key});

  final String kidId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidMerchantRulesBloc(
        getIt<FamilyPaymentsRepository>(),
        getIt<KidsRepository>(),
        kidId,
      )..add(const KidMerchantRulesStarted()),
      child: const _KidMerchantRulesView(),
    );
  }
}

class _KidMerchantRulesView extends StatefulWidget {
  const _KidMerchantRulesView();

  @override
  State<_KidMerchantRulesView> createState() => _KidMerchantRulesViewState();
}

class _KidMerchantRulesViewState extends State<_KidMerchantRulesView> {
  final _searchController = TextEditingController();
  KidMerchantRules _rules = const KidMerchantRules();
  int _seenForm = 0;
  int _seenAllow = 0;
  int _seenNotice = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onState(KidMerchantRulesState state) {
    if (state.formNonce != _seenForm &&
        state.status == KidMerchantRulesStatus.ready) {
      _seenForm = state.formNonce;
      _rules = state.rules;
    }
    if (state.allowNonce != _seenAllow) {
      _seenAllow = state.allowNonce;
      final id = state.allowedBusinessId;
      if (id != null) _allowLocal(id);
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

  void _allowLocal(String id) {
    final allowedIds = List<String>.from(_rules.allowedBusinessIds);
    final blockedIds = List<String>.from(_rules.blockedBusinessIds);
    blockedIds.remove(id);
    if (!allowedIds.contains(id)) allowedIds.add(id);
    _rules = KidMerchantRules(
      allowedCategoryIds: _rules.allowedCategoryIds,
      blockedCategoryIds: _rules.blockedCategoryIds,
      allowedBusinessIds: allowedIds,
      blockedBusinessIds: blockedIds,
    );
  }

  void _search(BuildContext context) {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    context.read<KidMerchantRulesBloc>().add(
      KidMerchantRulesSearchRequested(query),
    );
  }

  int _categoryId(Map<String, dynamic> item) =>
      int.tryParse('${item['categoryId'] ?? item['id']}') ?? 0;

  String _categoryName(Map<String, dynamic> item) =>
      '${item['name'] ?? item['displayName'] ?? 'Categoría'}';

  String _businessId(Map<String, dynamic> item) =>
      '${item['businessId'] ?? item['id']}';

  String _businessName(Map<String, dynamic> item) =>
      '${item['name'] ?? item['displayName'] ?? 'Comercio'}';

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidMerchantRulesBloc, KidMerchantRulesState>(
      listener: (context, state) => _onState(state),
      builder: (context, state) {
        final loading =
            state.status == KidMerchantRulesStatus.initial ||
            state.status == KidMerchantRulesStatus.loading;
        return Scaffold(
          appBar: AppBar(title: const Text('Comercios')),
          body: loading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CiervoLoadingState(itemCount: 4),
                )
              : state.status == KidMerchantRulesStatus.failure
              ? Padding(
                  padding: pagePaddingOf(context),
                  child: CiervoErrorState(
                    title: 'No pudimos cargar las reglas',
                    description: state.errorMessage ?? '',
                    onRetry: () => context.read<KidMerchantRulesBloc>().add(
                      const KidMerchantRulesStarted(),
                    ),
                  ),
                )
              : ListView(
                  padding: pagePaddingOf(context),
                  children: [
                    CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Categorías permitidas',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          ...state.categories.map((item) {
                            final id = _categoryId(item);
                            final allowed = _rules.allowedCategoryIds.contains(
                              id,
                            );
                            final blocked = _rules.blockedCategoryIds.contains(
                              id,
                            );
                            return CheckboxListTile(
                              value: allowed,
                              secondary: blocked
                                  ? const Icon(Icons.block, color: Colors.red)
                                  : null,
                              title: Text(_categoryName(item)),
                              subtitle: blocked
                                  ? const Text('Bloqueada')
                                  : allowed
                                  ? const Text('Permitida')
                                  : null,
                              onChanged: (value) => setState(() {
                                final allowedIds = List<int>.from(
                                  _rules.allowedCategoryIds,
                                );
                                final blockedIds = List<int>.from(
                                  _rules.blockedCategoryIds,
                                );
                                blockedIds.remove(id);
                                if (value == true) {
                                  if (!allowedIds.contains(id)) {
                                    allowedIds.add(id);
                                  }
                                } else {
                                  allowedIds.remove(id);
                                }
                                _rules = KidMerchantRules(
                                  allowedCategoryIds: allowedIds,
                                  blockedCategoryIds: blockedIds,
                                  allowedBusinessIds: _rules.allowedBusinessIds,
                                  blockedBusinessIds: _rules.blockedBusinessIds,
                                );
                              }),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CiervoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Buscar comercio',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  decoration: const InputDecoration(
                                    hintText: 'Nombre del comercio',
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: state.searching
                                    ? null
                                    : () => _search(context),
                                icon: state.searching
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.search),
                              ),
                            ],
                          ),
                          ...state.searchResults.map((item) {
                            final id = _businessId(item);
                            final allowed = _rules.allowedBusinessIds.contains(
                              id,
                            );
                            final blocked = _rules.blockedBusinessIds.contains(
                              id,
                            );
                            return ListTile(
                              title: Text(_businessName(item)),
                              subtitle: Text(
                                blocked
                                    ? 'Bloqueado'
                                    : allowed
                                    ? 'Permitido'
                                    : 'Sin regla',
                              ),
                              trailing: Wrap(
                                spacing: 4,
                                children: [
                                  IconButton(
                                    tooltip: 'Permitir',
                                    onPressed: () => context
                                        .read<KidMerchantRulesBloc>()
                                        .add(KidMerchantRulesAllowBusiness(id)),
                                    icon: const Icon(
                                      Icons.check_circle_outline,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Bloquear',
                                    onPressed: () => setState(() {
                                      final allowedIds = List<String>.from(
                                        _rules.allowedBusinessIds,
                                      );
                                      final blockedIds = List<String>.from(
                                        _rules.blockedBusinessIds,
                                      );
                                      allowedIds.remove(id);
                                      if (!blockedIds.contains(id)) {
                                        blockedIds.add(id);
                                      }
                                      _rules = KidMerchantRules(
                                        allowedCategoryIds:
                                            _rules.allowedCategoryIds,
                                        blockedCategoryIds:
                                            _rules.blockedCategoryIds,
                                        allowedBusinessIds: allowedIds,
                                        blockedBusinessIds: blockedIds,
                                      );
                                    }),
                                    icon: const Icon(Icons.block),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    CiervoButton(
                      label: state.saving ? 'Guardando...' : 'Guardar reglas',
                      icon: Icons.save_outlined,
                      state: state.saving
                          ? CiervoButtonState.loading
                          : CiervoButtonState.normal,
                      onPressed: state.saving
                          ? null
                          : () => context.read<KidMerchantRulesBloc>().add(
                              KidMerchantRulesSaveRequested(_rules),
                            ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
