// ignore_for_file: override_on_non_overriding_member

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:geolocator/geolocator.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:permission_handler/permission_handler.dart';

import '../location/location_permission_status.dart';
import '../notifications/notification_presenter.dart';
import '../location/location_service.dart';
import 'app_permission_state.dart';
import 'permission_kind.dart';

abstract interface class AppPermissionService {
  Future<bool> hasRequiredPermissions();

  Future<AppPermissionState> status(AppPermissionKind kind);

  Future<bool> openSettings();

  Future<void> requestRequiredEntryPermissions();

  Future<bool> requestLocationIfNeeded();

  Future<bool> requestNotificationsIfNeeded();

  /// Solicita cámara solo cuando el usuario va a escanear QR o tomar foto.
  Future<bool> requestCameraIfNeeded();

  /// Solicita acceso a contactos para encontrar usuarios CIERVO.
  Future<bool> requestContactsIfNeeded();
}

class DeviceAppPermissionService implements AppPermissionService {
  DeviceAppPermissionService(this._locationService);

  final LocationService _locationService;
  Future<void>? _entryRequestInFlight;
  DateTime? _lastEntryRequestAt;

  @override
  Future<bool> hasRequiredPermissions() async {
    final location = await _locationService.permissionStatus();
    final locationOk = location == AppLocationPermissionStatus.granted;
    final notificationOk = await _notificationGranted();
    return locationOk && notificationOk;
  }

  @override
  Future<AppPermissionState> status(AppPermissionKind kind) async {
    if (kind == AppPermissionKind.location) {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return AppPermissionState.serviceDisabled;
      }
      final value = await _locationService.permissionStatus();
      return switch (value) {
        AppLocationPermissionStatus.granted => AppPermissionState.granted,
        AppLocationPermissionStatus.denied => AppPermissionState.denied,
        AppLocationPermissionStatus.deniedForever =>
          AppPermissionState.permanentlyDenied,
        AppLocationPermissionStatus.serviceDisabled =>
          AppPermissionState.serviceDisabled,
        AppLocationPermissionStatus.unknown => AppPermissionState.unknown,
      };
    }
    if (kind == AppPermissionKind.nfc) {
      try {
        return await NfcManager.instance.isAvailable()
            ? AppPermissionState.granted
            : AppPermissionState.unavailable;
      } catch (_) {
        return AppPermissionState.unavailable;
      }
    }
    if (kind == AppPermissionKind.notifications) {
      try {
        final settings = await FirebaseMessaging.instance
            .getNotificationSettings();
        return switch (settings.authorizationStatus) {
          AuthorizationStatus.authorized => AppPermissionState.granted,
          AuthorizationStatus.provisional => AppPermissionState.limited,
          AuthorizationStatus.notDetermined => AppPermissionState.notDetermined,
          AuthorizationStatus.denied => _mapPermissionStatus(
            await Permission.notification.status,
          ),
        };
      } catch (_) {
        return _mapPermissionStatus(await Permission.notification.status);
      }
    }
    final value = await switch (kind) {
      AppPermissionKind.camera => Permission.camera.status,
      AppPermissionKind.contacts => Permission.contacts.status,
      AppPermissionKind.notifications ||
      AppPermissionKind.location ||
      AppPermissionKind.nfc => Future.value(PermissionStatus.denied),
    };
    return _mapPermissionStatus(value);
  }

  @override
  Future<bool> openSettings() => openAppSettings();

  @override
  Future<void> requestRequiredEntryPermissions() async {
    final inFlight = _entryRequestInFlight;
    if (inFlight != null) {
      await inFlight;
      return;
    }
    final last = _lastEntryRequestAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 2)) {
      return;
    }
    final request = _requestEntryPermissionsSequentially();
    _entryRequestInFlight = request;
    try {
      await request;
    } finally {
      if (identical(_entryRequestInFlight, request)) {
        _entryRequestInFlight = null;
        _lastEntryRequestAt = DateTime.now();
      }
    }
  }

  Future<void> _requestEntryPermissionsSequentially() async {
    // Ubicación primero: el diálogo de notificaciones no debe taparla.
    await requestLocationIfNeeded();
    await requestNotificationsIfNeeded();
  }

  Future<bool> _ensureLocationServicesEnabled() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (enabled) return true;
    return false;
  }

  @override
  Future<bool> requestLocationIfNeeded() async {
    if (!await _ensureLocationServicesEnabled()) return false;
    final status = await _locationService.permissionStatus();
    if (status == AppLocationPermissionStatus.granted) return true;
    if (status == AppLocationPermissionStatus.deniedForever) return false;
    return await _locationService.requestPermission() ==
        AppLocationPermissionStatus.granted;
  }

  @override
  Future<bool> requestNotificationsIfNeeded() async {
    final status = await Permission.notification.status;
    if (status.isGranted || status.isLimited) return true;
    if (status.isPermanentlyDenied || status.isRestricted) return false;
    final localPermission =
        await NotificationPresenter.requestDisplayPermission();
    if (!localPermission) return false;
    return _requestFirebaseMessagingPermission();
  }

  Future<bool> _requestFirebaseMessagingPermission() async {
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _notificationGranted() async {
    final status = await Permission.notification.status;
    return status.isGranted || status.isLimited;
  }

  @override
  Future<bool> requestCameraIfNeeded() async {
    final status = await Permission.camera.status;
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied || status.isRestricted) return false;
    final result = await Permission.camera.request();
    return result.isGranted;
  }

  @override
  Future<bool> requestContactsIfNeeded() async {
    final status = await Permission.contacts.status;
    if (status.isGranted || status.isLimited) return true;
    if (status.isPermanentlyDenied || status.isRestricted) return false;
    final result = await Permission.contacts.request();
    return result.isGranted || result.isLimited;
  }

  @override
  AppPermissionState _mapPermissionStatus(PermissionStatus status) {
    if (status.isGranted) return AppPermissionState.granted;
    if (status.isLimited) return AppPermissionState.limited;
    if (status.isPermanentlyDenied) {
      return AppPermissionState.permanentlyDenied;
    }
    if (status.isRestricted) return AppPermissionState.restricted;
    if (status.isDenied) return AppPermissionState.denied;
    return AppPermissionState.unknown;
  }
}
