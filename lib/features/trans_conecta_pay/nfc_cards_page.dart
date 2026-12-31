import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'nfc_cards_repository.dart';

class NfcCardsPage extends StatefulWidget {
  const NfcCardsPage({required this.repository, super.key});

  final NfcCardsRepository repository;

  @override
  State<NfcCardsPage> createState() => _NfcCardsPageState();
}

class _NfcCardsPageState extends State<NfcCardsPage> {
  late Future<List<NfcBankCard>> _cards = _load();
  String? _selectedId;

  Future<List<NfcBankCard>> _load() =>
      widget.repository.listCards(defaultTargetPlatform.name);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tarjetas bancarias para NFC')),
    body: FutureBuilder<List<NfcBankCard>>(
      future: _cards,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('No pudimos consultar las tarjetas.'),
                OutlinedButton(
                  onPressed: () => setState(() => _cards = _load()),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          );
        }
        final cards = snapshot.requireData;
        if (cards.isEmpty) {
          return const Center(
            child: Text('No hay tarjetas bancarias disponibles.'),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final card in cards)
              ListTile(
                leading: const Icon(Icons.credit_card),
                title: Text('${card.issuer} · ${card.network}'),
                subtitle: Text(
                  '•••• ${card.lastFour} · ${switch (card.eligibility) {
                    NfcCardEligibility.eligible => 'Elegible para activar',
                    NfcCardEligibility.ineligible => 'No elegible',
                    NfcCardEligibility.unknown => 'Elegibilidad por confirmar',
                  }}',
                ),
                selected: _selectedId == card.id,
                trailing: _selectedId == card.id
                    ? const Icon(Icons.check)
                    : null,
                enabled: card.eligibility == NfcCardEligibility.eligible,
                onTap: card.eligibility == NfcCardEligibility.eligible
                    ? () => setState(() => _selectedId = card.id)
                    : null,
              ),
            if (_selectedId != null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Para pagar con esta tarjeta falta activarla en el dispositivo.',
                ),
              ),
          ],
        );
      },
    ),
  );
}
