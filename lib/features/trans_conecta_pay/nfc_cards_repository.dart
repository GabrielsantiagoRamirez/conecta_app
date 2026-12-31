import '../../core/network/api_response_unwrapper.dart';
import '../../core/network/network_client.dart';

const transConectaNfcCardsEnabled = bool.fromEnvironment(
  'TRANS_CONECTA_NFC_CARDS_ENABLED',
);

enum NfcCardEligibility { eligible, ineligible, unknown }

class NfcBankCard {
  const NfcBankCard({
    required this.id,
    required this.issuer,
    required this.network,
    required this.lastFour,
    required this.eligibility,
  });

  factory NfcBankCard.fromJson(Map<String, dynamic> json) {
    final lastFour = json['lastFour'] as String;
    if (!RegExp(r'^[0-9]{4}$').hasMatch(lastFour)) {
      throw const FormatException('Terminación de tarjeta inválida');
    }
    return NfcBankCard(
      id: json['id'] as String,
      issuer: json['issuer'] as String,
      network: json['network'] as String,
      lastFour: lastFour,
      eligibility: switch (json['eligibility']) {
        'eligible' => NfcCardEligibility.eligible,
        'ineligible' => NfcCardEligibility.ineligible,
        _ => NfcCardEligibility.unknown,
      },
    );
  }

  final String id;
  final String issuer;
  final String network;
  final String lastFour;
  final NfcCardEligibility eligibility;
}

class NfcCardsRepository {
  const NfcCardsRepository(this._client);

  final NetworkClient _client;

  Future<List<NfcBankCard>> listCards(String platform) async {
    final response = await _client.dio.get<dynamic>(
      '/api/trans-conecta/nfc/cards',
      queryParameters: {'platform': platform},
    );
    final payload = unwrapApiMap(response.data);
    final cards = payload['items'];
    if (cards is! List) throw const FormatException('Listado NFC inválido');
    return cards
        .map((entry) => NfcBankCard.fromJson(entry as Map<String, dynamic>))
        .toList(growable: false);
  }
}
