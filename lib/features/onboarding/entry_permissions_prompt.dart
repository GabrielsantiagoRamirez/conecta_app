import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/notifications/ciervo_push_service.dart';
import '../../core/permissions/app_permission_service.dart';

/// Pide ubicación y luego notificaciones al entrar o al volver si caducaron
/// (por ejemplo “solo esta vez” en Android).
abstract final class EntryPermissionsPrompt {
  static Future<void> showIfNeeded(BuildContext context) async {
    await getIt<AppPermissionService>().requestRequiredEntryPermissions();
    if (!context.mounted) return;
    if (!getIt.isRegistered<CiervoPushService>()) return;
    final push = getIt<CiervoPushService>();
    await push.initialize();
    await push.syncTokenIfAuthenticated();
  }
}
