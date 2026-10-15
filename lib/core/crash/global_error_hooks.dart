import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../di/service_locator.dart';
import 'crash_reporting_service.dart';

/// Evita que un error no capturado cierre la app en release.
void installGlobalErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.dumpErrorToConsole(details, forceReport: kDebugMode);
    recordCaughtError(
      details.exception,
      details.stack ?? StackTrace.empty,
      fatal: false,
    );
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    recordCaughtError(error, stack, fatal: false);
    return true;
  };

  ErrorWidget.builder = (details) {
    return const Material(
      color: Color(0xFF0D0D0D),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No pudimos mostrar esta pantalla. Vuelve e intenta de nuevo.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFC9A227), fontSize: 16),
          ),
        ),
      ),
    );
  };
}

void recordCaughtError(
  Object error,
  StackTrace stack, {
  bool fatal = false,
}) {
  debugPrint('[error] ${error.runtimeType}: $error');
  if (!getIt.isRegistered<CrashReportingService>()) return;
  unawaited(
    getIt<CrashReportingService>().recordError(
      error,
      stack,
      fatal: fatal,
    ),
  );
}
