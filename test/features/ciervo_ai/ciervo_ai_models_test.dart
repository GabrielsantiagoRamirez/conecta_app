import 'package:ciervo_clud/features/ciervo_ai/domain/ciervo_ai_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CiervoAiStatus.fromJson lee acceso y tokens', () {
    final status = CiervoAiStatus.fromJson({
      'showEntry': true,
      'teaser': 'Teaser',
      'hasAccess': false,
      'periodEndsAt': null,
      'priceUsd': 10,
      'localAmount': 42000,
      'localCurrency': 'COP',
      'dailyTokenLimit': 10000,
      'tokensUsedToday': 12,
      'tokensRemainingToday': 0,
    });

    expect(status.showEntry, isTrue);
    expect(status.hasAccess, isFalse);
    expect(status.priceUsd, 10);
    expect(status.localAmount, 42000);
    expect(status.tokensRemainingToday, 0);
  });

  test('CiervoAiChatReply.fromJson lee plan y confirmación', () {
    final reply = CiervoAiChatReply.fromJson({
      'reply': 'Te propongo reservar y pagar.',
      'requiresUserConfirmation': true,
      'tokensRemainingToday': 9800,
      'agent': 'commercial',
      'proposedActions': ['marketplace', 'wallet'],
    });

    expect(reply.requiresUserConfirmation, isTrue);
    expect(reply.tokensRemainingToday, 9800);
    expect(reply.proposedActions, ['marketplace', 'wallet']);
  });
}
