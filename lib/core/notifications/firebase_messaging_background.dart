import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import 'notification_presenter.dart';

bool _backgroundHandlerBound = false;

/// Debe llamarse una sola vez, justo después de [Firebase.initializeApp]
/// y antes de mostrar la UI principal. Registrarlo tarde puede matar el proceso.
Future<void> bindFirebaseMessagingBackgroundHandler() async {
  if (_backgroundHandlerBound) return;
  try {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    _backgroundHandlerBound = true;
  } catch (error) {
    debugPrint('[FCM] onBackgroundMessage: $error');
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }

  // Si el payload trae `notification`, Android/iOS ya lo muestran en bandeja.
  // Solo presentamos local para pushes data-only (título/cuerpo en `data`).
  if (message.notification != null) return;

  await NotificationPresenter.showRemoteMessage(message);
}
