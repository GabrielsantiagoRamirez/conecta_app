import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_card.dart';
import '../../../../shared/widgets/ciervo_empty_state.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../kid_pay_for_me/presentation/pages/kid_pay_for_me_request_page.dart';
import '../../../kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../../kids_v2/domain/models/kids_v2_models.dart';
import '../bloc/kid_businesses_bloc.dart';

class KidBusinessesPage extends StatelessWidget {
  const KidBusinessesPage({this.repository, super.key});

  final KidsRepository? repository;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => KidBusinessesBloc(repository ?? getIt<KidsRepository>())
        ..add(const KidBusinessesStarted()),
      child: const _KidBusinessesView(),
    );
  }
}

class _KidBusinessesView extends StatefulWidget {
  const _KidBusinessesView();

  @override
  State<_KidBusinessesView> createState() => _KidBusinessesViewState();
}

class _KidBusinessesViewState extends State<_KidBusinessesView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    context.read<KidBusinessesBloc>().add(
      KidBusinessesStarted(query: _search.text),
    );
  }

  Future<void> _readQr() => _ask(
    title: 'Leer QR de comercio',
    label: 'Contenido del QR',
    onValue: (value) => context.read<KidBusinessesBloc>().add(
      KidBusinessesReadQr(value),
    ),
  );

  Future<void> _validateId() => _ask(
    title: 'Validar ID de comercio',
    label: 'ID numérico',
    onValue: (value) => context.read<KidBusinessesBloc>().add(
      KidBusinessesValidateId(value),
    ),
  );

  Future<void> _ask({
    required String title,
    required String label,
    required void Function(String value) onValue,
  }) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Validar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || value.isEmpty || !mounted) return;
    onValue(value);
  }

  void _openDetail(KidsCommerceItem item) {
    context.read<KidBusinessesBloc>().add(KidBusinessesOpen(item.commerceId));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidBusinessesBloc, KidBusinessesState>(
      listenWhen: (previous, current) =>
          previous.resolveSeq != current.resolveSeq ||
          (previous.errorMessage != current.errorMessage &&
              current.errorMessage != null &&
              current.resolved == null),
      listener: (context, state) {
        final item = state.resolved;
        if (item != null) {
          _openBusinessActions(item);
          context.read<KidBusinessesBloc>().add(
            const KidBusinessesClearResolved(),
          );
        }
      },
      builder: (context, state) {
        final loading =
            state.status == KidBusinessesStatus.loading ||
            state.status == KidBusinessesStatus.initial;
        final error = state.errorMessage;
        final items = state.items;
        return Scaffold(
      appBar: AppBar(title: const Text('Mis comercios')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: pagePaddingOf(context),
          children: [
            TextField(
              controller: _search,
              decoration: InputDecoration(
                labelText: 'Buscar',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: _load,
                ),
              ),
              onSubmitted: (_) => _load(),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _readQr,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Leer QR'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _validateId,
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Validar ID'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (loading)
              const CiervoLoadingState(itemCount: 4)
            else if (error != null)
              Text(error, textAlign: TextAlign.center)
            else if (items.isEmpty)
              const CiervoEmptyState(
                title: 'Sin comercios',
                description:
                    'No encontramos comercios CIERVO disponibles con esa búsqueda.',
                icon: Icons.storefront_outlined,
              )
            else
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: CiervoCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.storefront_outlined),
                      title: Text(item.name),
                      subtitle: Text(
                        [item.address, item.city]
                            .whereType<String>()
                            .where((value) => value.isNotEmpty)
                            .join(' · '),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openDetail(item),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
      },
    );
  }

  Future<void> _openBusinessActions(KidsCommerceItem item) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                item.name,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              if (item.address != null) Text(item.address!),
              Text(
                item.acceptsCiervoPayments
                    ? 'Acepta pagos CIERVO'
                    : 'No acepta pagos CIERVO',
              ),
              if (item.requiresReservation)
                const Text('Este comercio requiere reserva'),
              const SizedBox(height: AppSpacing.md),
              ListTile(
                leading: const Icon(Icons.family_restroom_outlined),
                title: const Text('Solicitar con Pindunk'),
                subtitle: const Text(
                  'El comercio y las reglas se validan antes de avisar a tu tutor',
                ),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => KidPayForMeRequestPage(
                        businessId: '${item.commerceId}',
                        businessName: item.name,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
