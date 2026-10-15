import 'package:ciervo_clud/core/notifications/notification_channels.dart';
import 'package:ciervo_clud/features/chat/data/dtos/chat_dtos.dart';
import 'package:ciervo_clud/features/notifications/data/dtos/app_notification_dto.dart';
import 'package:ciervo_clud/features/notifications/domain/entities/notification_badges.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('canal exclusivo de alerta usa ciervo_alerts', () {
    expect(
      CiervoNotificationChannels.resolveAndroidChannelId(
        type: 'chat_new_message',
        exclusive: true,
      ),
      'ciervo_alerts',
    );
    expect(
      CiervoNotificationChannels.usesExclusiveSound(
        sound: 'ciervo',
        exclusiveSoundFlag: 'true',
      ),
      isTrue,
    );
  });

  test('notificación parsea inboxGroup y acción sin borrar historial al leer', () {
    final item = AppNotificationDto.fromJson({
      'id': 123,
      'title': 'Pago recibido',
      'message': 'Te enviaron dinero',
      'type': 'wallet_credit',
      'inboxGroup': 'pagos',
      'actionLabel': 'Ver movimiento',
      'sound': 'ciervo',
      'exclusiveSound': true,
      'androidChannelId': 'ciervo_alerts',
      'deepLink': '/wallet',
      'isRead': false,
      'createdAt': '2026-09-01T12:00:00Z',
    }).toDomain();

    expect(item.inboxGroup, 'pagos');
    expect(item.actionLabel, 'Ver movimiento');
    expect(item.exclusiveSound, isTrue);
    expect(item.androidChannelId, 'ciervo_alerts');
    expect(item.deepLink, '/wallet');
  });

  test('badges incluyen compras y seguridad', () {
    final badges = NotificationBadges.fromJson({
      'total': 5,
      'wallet': 1,
      'chat': 1,
      'compras': 1,
      'seguridad': 0,
    });
    expect(badges.compras, 1);
    expect(badges.seguridad, 0);
  });

  test('chat archivado es solo lectura y se puede reportar', () {
    final conversation = conversationFromJson({
      'id': 9,
      'type': 'Direct',
      'status': 'Archived',
      'folder': 'history',
      'readOnly': true,
      'canSend': false,
      'canReport': true,
      'inAppChatOnly': true,
    });
    expect(conversation.canSend, isFalse);
    expect(conversation.isHistory, isTrue);
    expect(conversation.canReport, isTrue);
  });
}
