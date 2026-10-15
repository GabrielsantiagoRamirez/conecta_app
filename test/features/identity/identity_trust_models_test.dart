import 'package:ciervo_clud/features/chat/data/dtos/chat_dtos.dart';
import 'package:ciervo_clud/features/identity/data/identity_trust_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('privacy check request asks for friendship without exposing score', () {
    final check = PrivacyCheck.fromJson({
      'globalUserId': 12,
      'decision': 'request',
      'reason': 'FRIENDSHIP_REQUIRED',
      'canMessage': false,
    });
    expect(check.needsRequest, isTrue);
    expect(check.userMessage, contains('solicitud de amistad'));
  });

  test('peer notice only uses public level labels', () {
    final notice = PeerSecurityNotice.fromJson({
      'globalUserId': 9,
      'level': 'HIGH',
      'message': 'Ten cuidado con pagos a desconocidos.',
    });
    expect(notice.shouldShow, isTrue);
    expect(notice.publicLevel, 'Alto');
  });

  test('kids denied shows master notice', () {
    final auth = KidsServiceAuthorization.fromJson({
      'globalUserId': 3,
      'authorized': false,
      'permission': 'denied',
      'service': 'ciervo_club',
    });
    expect(auth.isDenied, isTrue);
    expect(auth.userMessage, 'Se notificará al Master.');
  });

  test('chat message parses safetyWarning from metadata', () {
    final message = messageFromJson({
      'id': 1,
      'body': 'Hola',
      'messageType': 'Text',
      'isOwnMessage': true,
      'metadataJson': {'safetyWarning': 'Revisa con cuidado este pago.'},
    });
    expect(message.safetyWarning, 'Revisa con cuidado este pago.');
  });
}
