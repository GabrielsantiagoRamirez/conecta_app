import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'app/app_router.dart';
import 'core/di/service_locator.dart';
import 'core/experience/experience_mode.dart';
import 'core/experience/experience_mode_bloc.dart';
import 'core/notifications/ciervo_push_service.dart';
import 'core/notifications/notifications_sync.dart';
import 'core/notifications/notification_events_listener.dart';
import 'core/session/session_manager.dart';
import 'core/session/session_state.dart';
import 'core/sync/smart_sync_engine.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/keyboard_utils.dart';
import 'features/auth/presentation/pages/splash_page.dart';
import 'features/memberships/presentation/bloc/membership_bloc.dart';
import 'features/notifications/presentation/bloc/notification_badges_bloc.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

class CiervoApp extends StatefulWidget {
  const CiervoApp({super.key});

  @override
  State<CiervoApp> createState() => _CiervoAppState();
}

class _CiervoAppState extends State<CiervoApp> with WidgetsBindingObserver {
  late final GoRouter _router;
  late final SessionManager _sessionManager;
  late final StreamSubscription<SessionState> _sessionSubscription;
  late final NotificationBadgesBloc _badgesBloc;
  late final ExperienceModeBloc _experienceModeBloc;
  StreamSubscription<void>? _notificationsSyncSubscription;
  SessionStatus? _handledSessionStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final sync = getIt<SmartSyncEngine>();
    unawaited(sync.restore());
    sync.setForeground(true);
    _sessionManager = getIt<SessionManager>();
    _badgesBloc = getIt<NotificationBadgesBloc>();
    getIt<CiervoPushService>().bindNavigator(rootNavigatorKey);
    _experienceModeBloc = context.read<ExperienceModeBloc>();
    _router = createAppRouter(
      _sessionManager,
      _experienceModeBloc,
      navigatorKey: rootNavigatorKey,
    );
    _sessionSubscription = _sessionManager.stream.listen(_onSessionChanged);
    _notificationsSyncSubscription = getIt<NotificationsSync>().onRefresh
        .listen((_) {
          _badgesBloc.add(const NotificationBadgesRefresh());
        });
    _onSessionChanged(_sessionManager.state);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initPushQuietly());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionSubscription.cancel();
    _notificationsSyncSubscription?.cancel();
    stopNotificationEventsListener();
    getIt<SmartSyncEngine>().setForeground(false);
    super.dispose();
  }

  void _onSessionChanged(SessionState state) {
    if (_handledSessionStatus == state.status) return;
    _handledSessionStatus = state.status;
    if (state.status == SessionStatus.authenticated) {
      unawaited(_initPushQuietly());
      startNotificationEventsListener();
      _badgesBloc.add(const NotificationBadgesRefresh());
      getIt<MembershipBloc>().add(MembershipLoad());
    } else {
      stopNotificationEventsListener(clearCursor: true);
      getIt<MembershipBloc>().add(MembershipClear());
      _badgesBloc.add(const NotificationBadgesClear());
      if (state.status == SessionStatus.unauthenticated) {
        _experienceModeBloc.add(const ExperienceModeRequireSelection());
      }
    }
  }

  /// FCM sin diálogos de GPS/notificaciones. Esos permisos se piden en Inicio,
  /// no al abrir: en varios Android eso parpadea y mata el proceso.
  Future<void> _initPushQuietly() async {
    try {
      await getIt<CiervoPushService>().initialize();
      await getIt<CiervoPushService>().syncTokenIfAuthenticated();
    } catch (error) {
      debugPrint('[FCM] init diferido: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `inactive` ocurre al abrir el teclado o un diálogo. Cortar SSE / pedir
    // permisos ahí reconstruye la app y parece que "parpadea" en cualquier vista.
    if (state == AppLifecycleState.resumed) {
      getIt<SmartSyncEngine>().setForeground(true);
      if (_sessionManager.state.status == SessionStatus.authenticated) {
        startNotificationEventsListener();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      getIt<SmartSyncEngine>().setForeground(false);
      stopNotificationEventsListener();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _badgesBloc,
      child: BlocBuilder<ExperienceModeBloc, ExperienceModeState>(
        builder: (context, state) {
          return MaterialApp.router(
            title: 'Trans Conecta',
            debugShowCheckedModeBanner: false,
            locale: const Locale('es'),
            supportedLocales: const [
              Locale('es'),
              Locale('es', 'CL'),
              Locale('es', 'CO'),
              Locale('es', 'MX'),
              Locale('es', 'PE'),
              Locale('es', 'AR'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.day(),
            darkTheme: AppTheme.dark(),
            themeMode: state.mode == ExperienceMode.day
                ? ThemeMode.light
                : ThemeMode.dark,
            routerConfig: _router,
            builder: (context, child) {
              return DismissKeyboardScope(child: child ?? const SplashPage());
            },
          );
        },
      ),
    );
  }
}
