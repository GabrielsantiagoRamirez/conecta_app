import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Canales Android alineados con FcmPushService / NotificationCatalog.
abstract final class CiervoNotificationChannels {
  static const messages = 'ciervo_messages';
  static const wallet = 'ciervo_wallet';
  static const pagos = 'ciervo_pagos';
  static const reservas = 'ciervo_reservas';
  static const delivery = 'ciervo_delivery';
  static const eventos = 'ciervo_eventos';
  static const promociones = 'ciervo_promociones';
  static const recompensas = 'ciervo_recompensas';
  static const seguridad = 'ciervo_seguridad';
  static const sistema = 'ciervo_sistema';
  static const alerts = 'ciervo_alerts';

  static const brandColor = 0xFFD4AF37;
  static const exclusiveSound = 'ciervo';

  static bool usesExclusiveSound({
    required String? sound,
    required String? exclusiveSoundFlag,
  }) {
    final exclusive = (exclusiveSoundFlag ?? '').toLowerCase();
    if (exclusive == 'true' || exclusive == '1') return true;
    return (sound ?? '').trim().toLowerCase() == exclusiveSound;
  }

  static String resolveAndroidChannelId({
    String? androidChannelId,
    String? category,
    String? type,
    bool exclusive = false,
  }) {
    final requested = (androidChannelId ?? '').trim();
    if (requested.isNotEmpty) {
      if (requested == 'ubitt_trips' || requested == 'ciervo_ubitt') {
        return sistema;
      }
      return requested;
    }
    return exclusive ? alerts : channelForCategory(category ?? type);
  }

  static String channelForCategory(String? category) {
    final normalized = (category ?? '').toLowerCase();
    if (normalized.startsWith('secure')) return pagos;
    return switch (normalized) {
      'messages' || 'mensajes' || 'chat' => messages,
      'wallet' => wallet,
      'pagos' || 'payments' || 'payment' || 'secure' => pagos,
      'reservas' || 'reservations' || 'booking' => reservas,
      'delivery' || 'entregas' => delivery,
      'eventos' || 'events' || 'event' => eventos,
      'promociones' || 'promotions' || 'promo' => promociones,
      'recompensas' || 'rewards' || 'reward' => recompensas,
      'seguridad' || 'security' => seguridad,
      _ => sistema,
    };
  }

  static AndroidNotificationSound? soundForChannel({
    required String channelId,
    required bool exclusive,
  }) {
    if (exclusive || channelId == alerts) {
      return const RawResourceAndroidNotificationSound(exclusiveSound);
    }
    return null;
  }

  static List<AndroidNotificationChannel> androidChannels() {
    AndroidNotificationChannel channel(
      String id,
      String name,
      String description, {
      Importance importance = Importance.high,
      bool exclusive = false,
    }) {
      final sound = soundForChannel(channelId: id, exclusive: exclusive);
      return AndroidNotificationChannel(
        id,
        name,
        description: description,
        importance: importance,
        playSound: true,
        enableVibration: true,
        sound: sound,
      );
    }

    return [
      channel(messages, 'Mensajes', 'Nuevos mensajes y chat', exclusive: true),
      channel(wallet, 'Wallet', 'Saldo, recargas y tarjeta'),
      channel(pagos, 'Pagos', 'Pagos, transferencias y cobros', exclusive: true),
      channel(
        reservas,
        'Reservas',
        'Reservas y recordatorios',
        importance: Importance.defaultImportance,
      ),
      channel(delivery, 'Delivery', 'Pedidos y domiciliarios'),
      channel(
        eventos,
        'Eventos',
        'Entradas y eventos',
        importance: Importance.defaultImportance,
      ),
      channel(
        promociones,
        'Promociones',
        'Cupones y ofertas',
        importance: Importance.defaultImportance,
        exclusive: true,
      ),
      channel(
        recompensas,
        'Recompensas',
        'Puntos e insignias',
        importance: Importance.defaultImportance,
      ),
      channel(
        seguridad,
        'Seguridad',
        'Alertas de cuenta',
        importance: Importance.max,
        exclusive: true,
      ),
      channel(
        sistema,
        'Sistema',
        'Actualizaciones de Trans Conecta',
        importance: Importance.defaultImportance,
      ),
      channel(
        alerts,
        'Alertas Ciervo',
        'Avisos con sonido Ciervo',
        importance: Importance.max,
        exclusive: true,
      ),
    ];
  }

  static String labelForChannel(String channelId) => switch (channelId) {
    messages => 'Mensajes',
    wallet => 'Wallet',
    pagos => 'Pagos',
    reservas => 'Reservas',
    delivery => 'Delivery',
    eventos => 'Eventos',
    promociones => 'Promociones',
    recompensas => 'Recompensas',
    seguridad => 'Seguridad',
    alerts => 'Alertas Ciervo',
    _ => 'Sistema',
  };

  static String descriptionForChannel(String channelId) => switch (channelId) {
    messages => 'Nuevos mensajes y chat',
    wallet => 'Saldo, recargas y tarjeta',
    pagos => 'Pagos, transferencias y cobros',
    reservas => 'Reservas y recordatorios',
    delivery => 'Pedidos y domiciliarios',
    eventos => 'Entradas y eventos',
    promociones => 'Cupones y ofertas',
    recompensas => 'Puntos e insignias',
    seguridad => 'Alertas de cuenta',
    alerts => 'Avisos con sonido Ciervo',
    _ => 'Actualizaciones de Trans Conecta',
  };
}
