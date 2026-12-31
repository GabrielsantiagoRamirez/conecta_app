import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/crash/crash_reporting_service.dart';
import '../core/crash/global_error_hooks.dart';
import '../core/auth/auth_bootstrap_service.dart';
import '../core/di/service_locator.dart';
import '../core/media/android_photo_picker.dart';
import '../core/notifications/firebase_messaging_background.dart';
import '../features/memberships/presentation/bloc/membership_bloc.dart';
import '../core/experience/experience_mode_bloc.dart';
import '../core/session/session_manager.dart';
import '../core/storage/secure_storage.dart';
import '../core/utils/app_bloc_observer.dart';
import '../core/version/app_version_service.dart';
import '../features/auth/presentation/pages/splash_page.dart';
import '../firebase_options.dart';
import '../app.dart';
import '../shared/widgets/ciervo_error_state.dart';

Future<void> bootstrap() async {
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      configureAndroidPhotoPicker();
      installGlobalErrorHandlers();
      // FCM exige el handler de background ANTES de la UI principal.
      await _initializeFirebaseEarly();
      runApp(const _BootstrapRoot());
    },
    (error, stackTrace) {
      recordCaughtError(error, stackTrace, fatal: false);
    },
  );
}

Future<void> _initializeFirebaseEarly() async {
  if (!_hasValidFirebaseOptions()) {
    debugPrint(
      '[bootstrap] Firebase omitido: configura firebase_options.dart.',
    );
    return;
  }
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      ).timeout(const Duration(seconds: 8));
    }
    await bindFirebaseMessagingBackgroundHandler();
  } on TimeoutException {
    debugPrint('[bootstrap] Firebase init timeout');
  } catch (error) {
    debugPrint('[bootstrap] Firebase init: $error');
  }
}

bool _hasValidFirebaseOptions() {
  const placeholder = 'REPLACE_WITH_FLUTTERFIRE';
  final options = DefaultFirebaseOptions.currentPlatform;
  return options.apiKey != placeholder &&
      options.appId != placeholder &&
      options.messagingSenderId != placeholder;
}

class _BootstrapRoot extends StatefulWidget {
  const _BootstrapRoot();

  @override
  State<_BootstrapRoot> createState() => _BootstrapRootState();
}

class _BootstrapRootState extends State<_BootstrapRoot> {
  late final Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _initialization = _initialize();
  }

  Future<void> _initialize() async {
    await configureDependencies();
    unawaited(getIt<AppVersionService>().load());
    Bloc.observer = AppBlocObserver();

    try {
      await getIt<SessionManager>().restore().timeout(
        const Duration(seconds: 8),
      );
      await getIt<AuthBootstrapService>().reconcile().timeout(
        const Duration(seconds: 12),
      );
    } on TimeoutException {
      debugPrint('[bootstrap] session restore timeout');
      getIt<SessionManager>().markUnauthenticated();
    } catch (error, stackTrace) {
      debugPrint('[bootstrap] session restore failed: $error');
      getIt<SessionManager>().markUnauthenticated();
      if (getIt.isRegistered<CrashReportingService>()) {
        getIt<CrashReportingService>().recordError(
          error,
          stackTrace,
          fatal: false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const MaterialApp(
            debugShowCheckedModeBanner: false,
            home: SplashPage(),
          );
        }

        if (snapshot.hasError) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: CiervoErrorState(
                    title: 'No pudimos iniciar la app',
                    description:
                        'Revisa tu conexion e intenta abrir Trans Conecta de nuevo.',
                    onRetry: () {
                      setState(() {
                        _initialization = _initialize();
                      });
                    },
                  ),
                ),
              ),
            ),
          );
        }

        return MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) =>
                  ExperienceModeBloc(getIt<SecureStorage>())
                    ..add(const ExperienceModeRestore()),
            ),
            BlocProvider.value(value: getIt<MembershipBloc>()),
          ],
          child: const CiervoApp(),
        );
      },
    );
  }
}
