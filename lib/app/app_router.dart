import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../core/config/trans_conecta_scope.dart';
import '../core/di/service_locator.dart';
import '../core/session/auth_token_claims.dart';
import '../core/session/session_manager.dart';
import '../core/session/session_state.dart';
import '../core/utils/idempotency_key.dart';
import '../core/experience/experience_mode_bloc.dart';
import '../features/kid_auth/presentation/pages/kid_login_page.dart';
import '../features/kid_family_chat/presentation/bloc/kid_family_bloc.dart';
import '../features/kid_me/data/kid_me_repository.dart';
import '../features/kids_v2/presentation/pages/kids_qr_page.dart';
import '../features/master_kids/domain/models/master_kids_models.dart';
import '../features/master_kids/presentation/pages/master_kid_devices_page.dart';
import '../features/master_kids/presentation/pages/master_kids_security_page.dart';
import '../features/master_kids/presentation/pages/master_payment_requests_page.dart';
import '../features/master_kids/presentation/pages/business_kids_payment_page.dart';
import '../features/master_kids/presentation/pages/master_kid_rules_page.dart';
import '../features/master_kids/presentation/pages/create_master_kid_page.dart';
import '../features/business_nfc/presentation/business_nfc_charge_page.dart';
import '../features/business_point/presentation/pages/business_point_charge_page.dart';
import '../features/movie/domain/models/movie_commands.dart';
import '../features/movie/presentation/bloc/movie_bloc.dart';
import '../features/movie/presentation/bloc/movie_event.dart';
import '../features/movie/presentation/bloc/movie_realtime_bloc.dart';
import '../features/movie/presentation/pages/movie_pages.dart';
import '../features/tickets/presentation/pages/ticket_checkout_page.dart';
import '../features/tickets/presentation/pages/ticket_event_detail_page.dart';
import '../features/tickets/presentation/pages/ticket_seats_page.dart';
import '../features/tickets/presentation/pages/tickets_catalog_page.dart';
import '../features/tickets/presentation/pages/tickets_wallet_page.dart';
import '../features/marketplace/presentation/pages/marketplace_checkout_page.dart';
import '../features/marketplace/presentation/pages/marketplace_orders_page.dart';
import '../features/marketplace/presentation/pages/marketplace_page.dart';
import '../features/marketplace/presentation/pages/marketplace_promo_detail_page.dart';
import '../features/marketplace/presentation/pages/marketplace_scan_page.dart';
import '../features/marketplace/presentation/pages/marketplace_store_page.dart';
import '../features/auth/presentation/pages/login_page.dart';
import '../features/auth/presentation/pages/password_recovery_page.dart';
import '../features/auth/presentation/pages/register_page.dart';
import '../features/auth/presentation/pages/splash_page.dart';
import '../features/experience/presentation/pages/experience_mode_page.dart';
import '../features/ciervo_ai/presentation/pages/ciervo_ai_page.dart';
import '../features/friends/presentation/pages/friends_page.dart';
import '../features/commercial_trial/presentation/pages/commercial_trial_page.dart';
import '../features/payment_engine/data/pending_payment_link_store.dart';
import '../features/payment_engine/presentation/pages/payment_engine_home_page.dart';
import '../features/payment_engine/presentation/pages/payment_engine_pay_link_page.dart';
import '../features/trans_conecta_pay/trans_conecta_pay_config.dart';
import '../features/trans_conecta_pay/trans_conecta_pay_page.dart';
import 'account_route_gate.dart';
import 'app_router_refresh_stream.dart';
import 'realtime_lifecycle_scope.dart';
import 'route_access_policy.dart';

abstract final class AppRoutePaths {
  static const root = '/';
  static const splash = '/splash';
  static const login = '/login';
  static const kidLogin = '/kid-login';
  static const kidRegister = '/kid-register';
  static const passwordRecovery = '/password-recovery';
  static const firebaseLogin = '/firebase-login';
  static const firebaseRegister = '/firebase-register';
  static const register = '/register';
  static const experienceMode = '/experience-mode';
  static const movies = '/movies';
  static const tickets = '/tickets';
  static const ticketsWallet = '/tickets/wallet';
  static const movieHistory = '/movie/history';
  static const movieConsume = '/movie/consume';
  static const kidsQr = '/kids-v2/qr';
  static const paymentLink = '/payment-link';
  static const ai = '/ai';
  static const friends = '/friends';
  static const commercialTrial = '/commercial-trial';
}

GoRouter createAppRouter(
  SessionManager sessionManager,
  ExperienceModeBloc experienceModeBloc, {
  GlobalKey<NavigatorState>? navigatorKey,
}) {
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: sessionManager.state.status == SessionStatus.unknown
        ? AppRoutePaths.splash
        : sessionManager.state.status == SessionStatus.authenticated
        ? AppRoutePaths.root
        : AppRoutePaths.login,
    refreshListenable: AppRouterRefreshStream(
      sessionManager.stream,
      extraListenable: experienceModeBloc.stream,
    ),
    redirect: (context, state) async {
      final status = sessionManager.state.status;
      if (TransConectaScope.hidesPath(state.uri.path)) {
        return status == SessionStatus.authenticated
            ? AppRoutePaths.root
            : AppRoutePaths.login;
      }
      final location = state.matchedLocation;
      if (location == '/trans-conecta-pay' && !transConectaPayEnabled) {
        return AppRoutePaths.root;
      }
      final isAuthRoute =
          location == AppRoutePaths.login ||
          location == AppRoutePaths.kidLogin ||
          location == AppRoutePaths.kidRegister ||
          location == AppRoutePaths.passwordRecovery ||
          location == AppRoutePaths.firebaseLogin ||
          location == AppRoutePaths.firebaseRegister ||
          location == AppRoutePaths.register;
      final isSplash = location == AppRoutePaths.splash;

      if (status == SessionStatus.unknown) {
        return isSplash ? null : AppRoutePaths.splash;
      }

      final isPublicRoute = location == AppRoutePaths.commercialTrial;
      if (status == SessionStatus.unauthenticated) {
        final payToken = _payTokenFromUri(state.uri);
        if (payToken != null) {
          getIt<PendingPaymentLinkStore>().token = payToken;
        }
        return isAuthRoute || isPublicRoute ? null : AppRoutePaths.login;
      }

      if (isAuthRoute || isSplash) {
        final pending = getIt<PendingPaymentLinkStore>().token;
        if (pending != null && pending.isNotEmpty) {
          return '/pay/$pending';
        }
        return AppRoutePaths.root;
      }

      final token = await sessionManager.accessToken();
      final claims = token == null ? null : AuthTokenClaims.fromJwt(token);
      final role = RouteAccessPolicy.roleFromRouteKind(
        claims?.routeKind ?? 'Client',
      );
      if (!RouteAccessPolicy.canAccess(
        state.uri.path,
        role,
        isExplicitClient: claims?.isExplicitClient == true,
      )) {
        return AppRoutePaths.root;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutePaths.splash,
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: AppRoutePaths.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutePaths.passwordRecovery,
        builder: (context, state) {
          final email = state.uri.queryParameters['email'];
          return PasswordRecoveryPage(initialEmail: email);
        },
      ),
      GoRoute(
        path: AppRoutePaths.kidLogin,
        builder: (context, state) => const KidLoginPage(),
      ),
      GoRoute(
        path: AppRoutePaths.kidRegister,
        redirect: (_, _) => AppRoutePaths.kidLogin,
      ),
      GoRoute(
        path: AppRoutePaths.firebaseLogin,
        redirect: (_, state) => AppRoutePaths.login,
      ),
      GoRoute(
        path: AppRoutePaths.firebaseRegister,
        redirect: (_, state) => AppRoutePaths.register,
      ),
      GoRoute(
        path: AppRoutePaths.register,
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: AppRoutePaths.experienceMode,
        builder: (context, state) => const ExperienceModePage(),
      ),
      GoRoute(
        path: AppRoutePaths.paymentLink,
        builder: (context, state) => const PaymentEngineHomePage(),
      ),
      GoRoute(
        path: '/trans-conecta-pay',
        builder: (_, _) => const TransConectaPayPage(),
      ),
      GoRoute(
        path: AppRoutePaths.ai,
        builder: (context, state) => CiervoAiPage(
          city: state.extra is String ? state.extra as String : null,
        ),
      ),
      GoRoute(
        path: '/pay/:token',
        builder: (context, state) => PaymentEnginePayLinkPage(
          token: state.pathParameters['token'] ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutePaths.tickets,
        builder: (context, state) => const TicketsCatalogPage(),
      ),
      GoRoute(
        path: AppRoutePaths.ticketsWallet,
        builder: (context, state) => const TicketsWalletPage(),
      ),
      GoRoute(
        path: '/tickets/wallet/:ticketId',
        builder: (context, state) => TicketWalletDetailPage(
          ticketId: Uri.decodeComponent(state.pathParameters['ticketId']!),
        ),
      ),
      GoRoute(
        path: '/tickets/:eventId/seats',
        builder: (context, state) {
          final eventId = Uri.decodeComponent(state.pathParameters['eventId']!);
          final qty = int.tryParse(state.uri.queryParameters['qty'] ?? '') ?? 1;
          return TicketSeatsPage(
            eventId: eventId,
            quantity: qty.clamp(1, 20),
            ticketTypeId: state.uri.queryParameters['typeId'],
          );
        },
      ),
      GoRoute(
        path: '/tickets/:eventId/checkout',
        builder: (context, state) {
          final eventId = Uri.decodeComponent(state.pathParameters['eventId']!);
          final qty = int.tryParse(state.uri.queryParameters['qty'] ?? '') ?? 1;
          final seatsRaw = state.uri.queryParameters['seats'] ?? '';
          return TicketCheckoutPage(
            eventId: eventId,
            quantity: qty.clamp(1, 20),
            ticketTypeId: state.uri.queryParameters['typeId'],
            holdId: state.uri.queryParameters['holdId'],
            seatIds: seatsRaw
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList(),
          );
        },
      ),
      GoRoute(
        path: '/tickets/:eventId',
        builder: (context, state) => TicketEventDetailPage(
          eventId: Uri.decodeComponent(state.pathParameters['eventId']!),
        ),
      ),
      GoRoute(
        path: AppRoutePaths.movies,
        builder: (context, state) => const _MovieCatalogRoute(),
      ),
      GoRoute(
        path: '/movies/:movieId/showtimes',
        builder: (context, state) => BlocProvider(
          create: (_) => getIt<MovieBloc>(),
          child: MovieShowtimesPage(
            movieId: state.pathParameters['movieId']!,
            onShowtimeSelected: (showtime) async {
              final ticketCount = await _selectTicketCount(context);
              if (ticketCount == null || !context.mounted) return;
              await _startMovieShowtimeFlow(
                context,
                showtimeId: showtime.id,
                movieId: showtime.movieId,
                cinemaId: showtime.cinemaId,
                ticketCount: ticketCount,
              );
            },
          ),
        ),
      ),
      GoRoute(
        path: '/movies/showtimes/:showtimeId/seats',
        builder: (context, state) {
          final showtimeId = state.pathParameters['showtimeId']!;
          final movieId = state.uri.queryParameters['movieId'];
          final cinemaId = state.uri.queryParameters['cinemaId'];
          final requestId = state.uri.queryParameters['requestId'];
          final ticketCount =
              int.tryParse(state.uri.queryParameters['tickets'] ?? '') ?? 1;
          return BlocProvider(
            create: (_) => getIt<MovieBloc>(),
            child: MovieSeatsPage(
              showtimeId: showtimeId,
              ticketCount: ticketCount.clamp(1, 20),
              onSelectionReady: (codes) => _continueMovieFlow(
                context,
                showtimeId: showtimeId,
                movieId: movieId,
                cinemaId: cinemaId,
                requestId: requestId,
                ticketCount: ticketCount.clamp(1, 20),
                seatCodes: codes,
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: '/movie-requests/new',
        builder: (context, state) => _MovieRequestRoute(
          createCommand: state.extra is CreateMovieRequestCommand
              ? state.extra! as CreateMovieRequestCommand
              : null,
        ),
      ),
      GoRoute(
        path: '/movie-requests/:requestId',
        builder: (context, state) =>
            _MovieRequestRoute(requestId: state.pathParameters['requestId']),
      ),
      GoRoute(
        path: '/movie/reservation',
        builder: (context, state) {
          final args = state.extra;
          if (args is! _MovieReservationArgs) {
            return const _InvalidMovieRoute(
              message: 'No hay una reserva Movie activa para continuar.',
            );
          }
          return BlocProvider(
            create: (_) => getIt<MovieBloc>(),
            child: MovieReservationPage(
              createCommand: args.command,
              selectedSeatCodes: args.seatCodes,
              allowWalletPayment: args.allowWalletPayment,
              onConfirmed: (reservationId) =>
                  context.push('/movie/qr/$reservationId'),
            ),
          );
        },
      ),
      GoRoute(
        path: '/movie/qr/:reservationId',
        builder: (context, state) => BlocProvider(
          create: (_) => getIt<MovieBloc>(),
          child: MovieWalletQrPage(
            reservationId: state.pathParameters['reservationId']!,
          ),
        ),
      ),
      GoRoute(
        path: '/movie/reservations/:reservationId/payment',
        builder: (context, state) => BlocProvider(
          create: (_) => getIt<MovieBloc>(),
          child: MovieRequestPaymentPage(
            reservationId: state.pathParameters['reservationId']!,
            onConfirmed: (reservationId) =>
                context.push('/movie/qr/$reservationId'),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutePaths.movieHistory,
        builder: (context, state) => BlocProvider(
          create: (_) => getIt<MovieBloc>(),
          child: const MovieHistoryPageWidget(),
        ),
      ),
      GoRoute(
        path: AppRoutePaths.movieConsume,
        builder: (context, state) => BlocProvider(
          create: (_) => getIt<MovieBloc>(),
          child: const MovieQrConsumePage(),
        ),
      ),
      GoRoute(
        path: AppRoutePaths.kidsQr,
        builder: (context, state) => const _KidsQrRoute(),
      ),
      GoRoute(
        path: '/master/kids/:kidId/devices',
        builder: (context, state) {
          final kidId = int.tryParse(state.pathParameters['kidId'] ?? '');
          if (kidId == null || kidId <= 0) {
            return const _InvalidMovieRoute(
              message: 'Identificador Kids inválido.',
            );
          }
          return MasterKidDevicesPage(kidId: kidId);
        },
      ),
      GoRoute(
        path: '/master/payment-requests',
        builder: (context, state) => const MasterPaymentRequestsPage(),
      ),
      GoRoute(
        path: '/master/kids/create',
        builder: (context, state) => const CreateMasterKidPage(),
      ),
      GoRoute(
        path: '/business/kids-payment',
        builder: (context, state) => const BusinessKidsPaymentPage(),
      ),
      GoRoute(
        path: '/business/nfc',
        builder: (context, state) => const BusinessNfcChargePage(),
      ),
      GoRoute(
        path: '/business/point',
        builder: (context, state) {
          final raw = state.uri.queryParameters['businessId'];
          return BusinessPointChargePage(businessId: int.tryParse(raw ?? ''));
        },
      ),
      GoRoute(
        path: '/master/kids/:kidId/security',
        builder: (context, state) {
          final kidId = int.tryParse(state.pathParameters['kidId'] ?? '');
          if (kidId == null || kidId <= 0) {
            return const _InvalidMovieRoute(
              message: 'Identificador Kids inválido.',
            );
          }
          return MasterKidsSecurityPage(
            kidId: kidId,
            onExport: _shareAuditExport,
          );
        },
      ),
      GoRoute(
        path: '/master/kids/:kidId/rules',
        builder: (context, state) {
          final kidId = int.tryParse(state.pathParameters['kidId'] ?? '');
          if (kidId == null || kidId <= 0) {
            return const _InvalidMovieRoute(
              message: 'Identificador Kids inválido.',
            );
          }
          return MasterKidRulesPage(kidId: kidId);
        },
      ),
      GoRoute(
        path: AppRoutePaths.root,
        builder: (context, state) => const AccountRouteGate(),
      ),
      GoRoute(
        path: AppRoutePaths.friends,
        builder: (context, state) =>
            FriendsPage(pickForChat: state.uri.queryParameters['pick'] == '1'),
      ),
      GoRoute(
        path: '/friends/requests/:id',
        builder: (context, state) => FriendsPage(
          highlightFriendshipId: int.tryParse(state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: AppRoutePaths.commercialTrial,
        builder: (context, state) => const CommercialTrialPage(),
      ),
      GoRoute(
        path: '/marketplace',
        builder: (context, state) => const MarketplacePage(),
      ),
      GoRoute(
        path: '/marketplace/scan',
        builder: (context, state) => const MarketplaceScanPage(),
      ),
      GoRoute(
        path: '/marketplace/orders',
        builder: (context, state) => const MarketplaceOrdersPage(),
      ),
      GoRoute(
        path: '/marketplace/stores/:storeId',
        builder: (context, state) {
          final storeId =
              int.tryParse(state.pathParameters['storeId'] ?? '') ?? 0;
          return MarketplaceStorePage(storeId: storeId);
        },
      ),
      GoRoute(
        path: '/marketplace/promos/:promoId',
        builder: (context, state) {
          final promoId =
              int.tryParse(state.pathParameters['promoId'] ?? '') ?? 0;
          return MarketplacePromoDetailPage(promotionId: promoId);
        },
      ),
      GoRoute(
        path: '/marketplace/promos/:promoId/checkout',
        builder: (context, state) {
          final promoId =
              int.tryParse(state.pathParameters['promoId'] ?? '') ?? 0;
          final extra = state.extra;
          var quantity = 1;
          var paymentMethod = 'CIERVO';
          if (extra is Map) {
            quantity = int.tryParse('${extra['quantity'] ?? 1}') ?? 1;
            paymentMethod = '${extra['paymentMethod'] ?? 'CIERVO'}';
          }
          return MarketplaceCheckoutPage(
            promotionId: promoId,
            initialQuantity: quantity,
            initialPaymentMethod: paymentMethod,
          );
        },
      ),
    ],
  );
}

Future<void> _shareAuditExport(AuditExport export) {
  final bytes = Uint8List.fromList(export.bytes);
  return SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          bytes,
          mimeType: export.contentType,
          name: export.fileName,
        ),
      ],
      fileNameOverrides: [export.fileName],
      subject: 'Auditoría Kids CIERVO',
    ),
  );
}

Future<int?> _selectTicketCount(BuildContext context) {
  return showDialog<int>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: const Text('Cantidad de entradas'),
      children: [
        for (var count = 1; count <= 6; count++)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, count),
            child: Text('$count ${count == 1 ? 'entrada' : 'entradas'}'),
          ),
      ],
    ),
  );
}

Future<int?> _kidFamilyConversationId() async {
  final bloc = KidFamilyBloc(getIt<KidMeRepository>());
  bloc.add(const KidFamilyStarted());
  final state = await bloc.stream.firstWhere(
    (value) =>
        value.status == KidFamilyStatus.ready ||
        value.status == KidFamilyStatus.failure,
  );
  final id = int.tryParse(state.conversation?.id ?? '');
  await bloc.close();
  return id;
}

Future<void> _continueMovieFlow(
  BuildContext context, {
  required String showtimeId,
  required String? movieId,
  required String? cinemaId,
  String? requestId,
  required int ticketCount,
  required List<String> seatCodes,
}) async {
  final token = await getIt<SessionManager>().accessToken();
  if (!context.mounted || token == null) return;
  final isKid = AuthTokenClaims.fromJwt(token).routeKind == 'Kid';
  if (isKid && requestId == null) {
    final conversationId = await _kidFamilyConversationId();
    if (!context.mounted) return;
    if (conversationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No encontramos el chat familiar para solicitar la película.',
          ),
        ),
      );
      return;
    }
    context.push(
      '/movie-requests/new',
      extra: CreateMovieRequestCommand(
        conversationId: conversationId,
        movieId: movieId,
        cinemaId: cinemaId,
        showtimeId: showtimeId,
        ticketCount: ticketCount,
        idempotencyKey: IdempotencyKey.generate('movie-request'),
      ),
    );
    return;
  }

  context.push(
    '/movie/reservation',
    extra: _MovieReservationArgs(
      command: CreateMovieReservationCommand(
        showtimeId: showtimeId,
        movieId: movieId,
        cinemaId: cinemaId,
        movieRequestId: requestId,
        ticketCount: ticketCount,
        idempotencyKey: IdempotencyKey.generate('movie-reservation'),
      ),
      seatCodes: seatCodes,
      allowWalletPayment: !isKid,
    ),
  );
}

Future<void> _startMovieShowtimeFlow(
  BuildContext context, {
  required String showtimeId,
  required String movieId,
  required String cinemaId,
  required int ticketCount,
}) async {
  final token = await getIt<SessionManager>().accessToken();
  if (!context.mounted || token == null) return;
  final isKid = AuthTokenClaims.fromJwt(token).routeKind == 'Kid';
  if (!isKid) {
    context.push(
      '/movies/showtimes/$showtimeId/seats'
      '?movieId=$movieId&cinemaId=$cinemaId&tickets=$ticketCount',
    );
    return;
  }

  final conversationId = await _kidFamilyConversationId();
  if (!context.mounted) return;
  if (conversationId == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'No encontramos el chat familiar para solicitar la película.',
        ),
      ),
    );
    return;
  }
  context.push(
    '/movie-requests/new',
    extra: CreateMovieRequestCommand(
      conversationId: conversationId,
      movieId: movieId,
      cinemaId: cinemaId,
      showtimeId: showtimeId,
      ticketCount: ticketCount,
      idempotencyKey: IdempotencyKey.generate('movie-request'),
    ),
  );
}

class _MovieReservationArgs {
  const _MovieReservationArgs({
    required this.command,
    required this.seatCodes,
    required this.allowWalletPayment,
  });

  final CreateMovieReservationCommand command;
  final List<String> seatCodes;
  final bool allowWalletPayment;
}

class _MovieCatalogRoute extends StatelessWidget {
  const _MovieCatalogRoute();

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: getIt<SessionManager>().accessToken(),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final token = snapshot.data;
      final claims = token == null ? null : AuthTokenClaims.fromJwt(token);
      return BlocProvider(
        create: (_) => getIt<MovieBloc>(),
        child: MovieCatalogPage(
          maximumMinimumAge: claims?.routeKind == 'Kid' ? claims?.age : null,
          onHistoryRequested: () => context.push(AppRoutePaths.movieHistory),
          onMovieSelected: (movie) =>
              context.push('/movies/${movie.id}/showtimes'),
        ),
      );
    },
  );
}

class _MovieRequestRoute extends StatelessWidget {
  const _MovieRequestRoute({this.requestId, this.createCommand});

  final String? requestId;
  final CreateMovieRequestCommand? createCommand;

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: getIt<SessionManager>().accessToken(),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final token = snapshot.data;
      final canDecide =
          token != null && AuthTokenClaims.fromJwt(token).routeKind == 'Client';
      return MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => getIt<MovieBloc>()),
          BlocProvider(
            create: (_) =>
                getIt<MovieRealtimeBloc>()..add(const MovieRealtimeStart()),
          ),
        ],
        child: _MovieRequestRealtimeView(
          requestId: requestId,
          createCommand: createCommand,
          canDecide: canDecide,
        ),
      );
    },
  );
}

class _MovieRequestRealtimeView extends StatelessWidget {
  const _MovieRequestRealtimeView({
    required this.requestId,
    required this.createCommand,
    required this.canDecide,
  });

  final String? requestId;
  final CreateMovieRequestCommand? createCommand;
  final bool canDecide;

  @override
  Widget build(BuildContext context) => RealtimeLifecycleScope(
    onPause: () =>
        context.read<MovieRealtimeBloc>().add(const MovieRealtimeStop()),
    onResume: () {
      final realtime = context.read<MovieRealtimeBloc>();
      realtime.add(MovieRealtimeStart(cursor: realtime.state.cursor));
    },
    child: BlocListener<MovieRealtimeBloc, MovieRealtimeState>(
      listenWhen: (previous, current) =>
          current.events.length > previous.events.length,
      listener: (context, state) {
        final activeId =
            requestId ?? context.read<MovieBloc>().state.request?.id;
        if (activeId == null || state.events.isEmpty) return;
        final event = state.events.last;
        if (event.aggregateId == activeId ||
            event.payloadJson?.contains(activeId) == true) {
          context.read<MovieBloc>().add(MovieLoadRequest(activeId));
        }
      },
      child: MovieRequestPage(
        requestId: requestId,
        createCommand: createCommand,
        canDecide: canDecide,
        onApproved: canDecide
            ? null
            : (request) => context.push(
                '/movies/showtimes/${request.showtimeId}/seats'
                '?movieId=${request.movieId}'
                '&cinemaId=${request.cinemaId}'
                '&tickets=${request.ticketCount}'
                '&requestId=${request.id}',
              ),
        onPayReservation: canDecide
            ? (reservationId) =>
                  context.push('/movie/reservations/$reservationId/payment')
            : null,
      ),
    ),
  );
}

class _InvalidMovieRoute extends StatelessWidget {
  const _InvalidMovieRoute({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Movie')),
    body: Center(child: Text(message)),
  );
}

class _KidsQrRoute extends StatelessWidget {
  const _KidsQrRoute();

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: getIt<SessionManager>().accessToken(),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final token = snapshot.data;
      final claims = token == null ? null : AuthTokenClaims.fromJwt(token);
      final kidId = claims?.childProfileId;
      if (kidId == null) {
        return const _InvalidMovieRoute(
          message: 'La sesión actual no contiene una identidad Kids válida.',
        );
      }
      return KidsQrBootstrapPage(
        kidId: kidId,
        sessionNamespace: claims?.userId ?? 'kid-$kidId',
      );
    },
  );
}

String? _payTokenFromUri(Uri uri) {
  final segments = uri.pathSegments
      .where((segment) => segment.isNotEmpty)
      .toList();
  if (segments.length >= 2 &&
      segments[segments.length - 2].toLowerCase() == 'pay') {
    final token = segments.last.trim();
    if (token.isNotEmpty) return token;
  }
  return null;
}
