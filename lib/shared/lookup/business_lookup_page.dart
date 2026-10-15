import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/service_locator.dart';
import '../../core/theme/app_spacing.dart';
import '../../features/kids_v2/data/repositories/kids_v2_repositories.dart';
import '../../features/kids_v2/domain/models/kids_v2_models.dart';
import '../../features/wallet/presentation/widgets/transfer_directory_actions.dart';
import '../../shared/widgets/ciervo_card.dart';
import '../../shared/widgets/raw_qr_scanner_page.dart';
import 'business_lookup_bloc.dart';
import 'business_lookup_hit.dart';

enum BusinessLookupAction { search, scanQr }

class BusinessLookupPage extends StatelessWidget {
  const BusinessLookupPage({
    this.title = 'Elegir comercio',
    super.key,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BusinessLookupBloc(getIt<KidsRepository>()),
      child: _BusinessLookupView(title: title),
    );
  }
}

class _BusinessLookupView extends StatefulWidget {
  const _BusinessLookupView({required this.title});

  final String title;

  @override
  State<_BusinessLookupView> createState() => _BusinessLookupViewState();
}

class _BusinessLookupViewState extends State<_BusinessLookupView> {
  final _query = TextEditingController();
  BusinessLookupAction _selected = BusinessLookupAction.search;
  int _seenScanSeq = 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() {
    setState(() => _selected = BusinessLookupAction.search);
    context.read<BusinessLookupBloc>().add(BusinessLookupSearch(_query.text));
  }

  Future<void> _scan() async {
    setState(() => _selected = BusinessLookupAction.scanQr);
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const RawQrScannerPage(
          title: 'Escanear comercio',
          hint: 'Apunta al QR del negocio. Te mostraremos el nombre y el ID.',
        ),
      ),
    );
    if (!mounted || raw == null || raw.isEmpty) return;
    context.read<BusinessLookupBloc>().add(BusinessLookupReadQr(raw));
  }

  BusinessLookupHit _hit(KidsCommerceItem item) => BusinessLookupHit(
    id: '${item.commerceId}',
    name: item.name,
    city: item.city,
    address: item.address,
  );

  @override
  Widget build(BuildContext context) {
    final lookup = context.watch<BusinessLookupBloc>().state;
    return BlocListener<BusinessLookupBloc, BusinessLookupState>(
      listenWhen: (previous, next) => previous.scanSeq != next.scanSeq,
      listener: (context, state) {
        final item = state.scanned;
        if (item == null || state.scanSeq == _seenScanSeq) return;
        _seenScanSeq = state.scanSeq;
        Navigator.of(context).pop(_hit(item));
      },
      child: Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          CiervoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '¿Qué comercio es?',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Busca por nombre o escanea el QR. Verás el nombre y el ID, no hace falta memorizar números.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                TransferDirectoryActions(
                  actions: const [
                    TransferDirectoryAction.search,
                    TransferDirectoryAction.scanQr,
                  ],
                  selected: _selected == BusinessLookupAction.search
                      ? TransferDirectoryAction.search
                      : TransferDirectoryAction.scanQr,
                  onSelected: (action) {
                    if (action == TransferDirectoryAction.scanQr) {
                      _scan();
                      return;
                    }
                    setState(() => _selected = BusinessLookupAction.search);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    labelText: 'Nombre del comercio',
                    hintText: 'Ej. Ciervo Burger Funza',
                    prefixIcon: const Icon(Icons.storefront_outlined),
                    suffixIcon: IconButton(
                      tooltip: 'Buscar',
                      onPressed: lookup.searching ? null : _search,
                      icon: lookup.searching
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.search),
                    ),
                  ),
                ),
                if (lookup.error != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    lookup.error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ...lookup.results.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: CiervoCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.storefront_outlined),
                  title: Text(item.name),
                  subtitle: Text(_hit(item).subtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).pop(_hit(item)),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }
}
