import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/trans_conecta_scope.dart';
import '../../core/di/service_locator.dart';
import '../../core/session/auth_token_claims.dart';
import '../../core/session/session_manager.dart';
import '../../features/kid_wallet/presentation/pages/kid_wallet_page.dart';
import '../../features/bonuses/presentation/pages/bonus_detail_page.dart';
import '../../features/bonuses/presentation/pages/bonuses_pages.dart';
import '../../features/chat/presentation/pages/chat_conversation_page.dart';
import '../../features/chat/presentation/pages/chat_inbox_page.dart';
import '../../features/loyalty/presentation/pages/loyalty_benefits_page.dart';
import '../../features/notifications/domain/entities/app_notification.dart';
import '../../features/profile/presentation/pages/profile_page.dart';
import '../../features/qr_hub/presentation/pages/qr_hub_page.dart';
import '../../features/reservations/presentation/pages/reservations_page.dart';
import '../../features/vakupli/presentation/pages/vakupli_page.dart';
import '../../features/secure_shipment/presentation/pages/secure_shipment_detail_page.dart';
import '../../features/secure_shipment/presentation/pages/secure_shipment_list_page.dart';
import '../../features/wallet/presentation/pages/payment_requests_page.dart';
import '../../features/wallet/presentation/pages/wallet_page.dart';
import '../../features/family_payments/presentation/pages/family_payment_navigation.dart';
import '../../features/universal_nfc/presentation/pages/kids_nfc_parent_approvals_page.dart';
import '../../features/universal_nfc/presentation/pages/universal_nfc_pay_page.dart';
import '../../features/friends/presentation/pages/friends_page.dart';
import '../../features/home/domain/entities/home_place.dart';
import '../../features/place_detail/presentation/pages/place_detail_page.dart';
import '../../core/utils/ciervo_business_share_link.dart';
import 'notification_deep_link_parser.dart';

/// Navega desde una notificacion (in-app o push) a la pantalla correspondiente.
class NotificationDeepLink {
  const NotificationDeepLink._();

  static bool open(BuildContext context, AppNotification item) {
    if (TransConectaScope.hidesNotification(' ')) return false;
    final link = item.deepLink ?? _fallback(item);
    if (link != null && link.isNotEmpty) {
      return _openPath(context, link, item);
    }
    return _openByType(context, item);
  }

  static bool openFromPayload(BuildContext context, Map<String, dynamic> data) {
    if (['type', 'category', 'resourceType', 'deepLink'].any(
      (key) => TransConectaScope.hidesNotification(data[key]?.toString() ?? ''),
    )) {
      return false;
    }
    if (FamilyPaymentNavigation.openFromPayload(context, data)) {
      return true;
    }
    final type = (data['type'] ?? '').toString().toLowerCase();
    final resource = (data['resourceType'] ?? '').toString().toLowerCase();
    if (resource == 'loyalty' || type.startsWith('loyalty_')) {
      _push(context, const LoyaltyBenefitsPage());
      return true;
    }
    final deepLink = data['deepLink']?.toString();
    if (deepLink != null && deepLink.isNotEmpty) {
      return _openPath(context, deepLink, null);
    }
    final category = data['category']?.toString() ?? '';
    return _openByCategory(context, type, category, data);
  }

  static String? _fallback(AppNotification item) {
    if (item.bookingId != null) return '/reservations/${item.bookingId}';
    if (item.ticketId != null) return '/events/tickets/${item.ticketId}';
    if (item.eventId != null) return '/events/${item.eventId}';
    if (item.businessId != null) return '/businesses/${item.businessId}';
    if (item.couponId != null) return '/promotions/coupons/${item.couponId}';
    if (item.rewardId != null) return '/rewards/${item.rewardId}';
    if (item.giftCardId != null) return '/wallet/gift-cards/${item.giftCardId}';
    return null;
  }

  static bool _openPath(
    BuildContext context,
    String link,
    AppNotification? item,
  ) {
    final path = NotificationDeepLinkParser.parse(link);
    if (path == null || TransConectaScope.hidesPath(path)) return false;
    final lower = path.toLowerCase();

    if (_isGuardedRouterPath(lower)) {
      context.push(path);
      return true;
    }

    if (FamilyPaymentNavigation.openFromDeepLink(context, path)) {
      return true;
    }

    if (lower.startsWith('/chat') || lower.contains('/conversations/')) {
      final id = _segmentId(path);
      if (id != null) {
        _push(context, ChatConversationPage(conversationId: id));
        return true;
      }
      _push(context, const ChatInboxPage());
      return true;
    }
    if (lower.contains('/payment-request') ||
        lower.contains('/payment_request')) {
      _push(context, const PaymentRequestsPage());
      return true;
    }
    if (lower.contains('/vaku') ||
        lower.contains('/vakupli') ||
        lower.contains('/vacu')) {
      _push(context, const VakupliPage());
      return true;
    }
    if (lower.startsWith('/b/') || lower.startsWith('/business/')) {
      final token = _segmentId(path);
      final businessId = token == null
          ? null
          : CiervoBusinessShareLink.decode(token);
      if (businessId != null) {
        _openBusinessPlace(context, businessId);
        return true;
      }
    }
    if (lower.startsWith('/businesses/') ||
        lower.startsWith('/place/') ||
        lower.startsWith('/places/')) {
      final id = _segmentId(path);
      if (id != null) {
        _openBusinessPlace(context, id);
        return true;
      }
    }
    if (lower.contains('/bonus') || lower.contains('/bonuses')) {
      final id = _segmentId(path);
      if (id != null) {
        _push(context, BonusDetailPage(bonusId: id));
        return true;
      }
      _push(context, const MyBonusesPage());
      return true;
    }
    if (lower.contains('/campaign') || lower.contains('/ads')) {
      _push(context, const BonusesCatalogPage());
      return true;
    }
    if (lower.contains('/secure-shipment') ||
        lower.contains('/secure_shipment')) {
      final id = _segmentId(path);
      if (id != null) {
        _push(context, SecureShipmentDetailPage(publicId: id));
        return true;
      }
      return false;
    }
    if (lower.contains('/wallet') || lower.contains('/nfc')) {
      _push(context, const WalletPage());
      return true;
    }
    if (lower.contains('/loyalty')) {
      _push(context, const LoyaltyBenefitsPage());
      return true;
    }
    if (lower.contains('/delivery') || lower.contains('/orders/')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Los domicilios de Trans Conecta ahora se piden en Ubitt.'),
        ),
      );
      return true;
    }
    if (lower.contains('/reserv') || lower.contains('/booking')) {
      _push(context, const ReservationsPage());
      return true;
    }
    if (lower.contains('/event') ||
        lower.contains('/ticket') ||
        lower.contains('/coupon') ||
        lower.contains('/reward') ||
        lower.contains('/qr')) {
      _push(context, const QrHubPage());
      return true;
    }
    if (lower.contains('/profile') ||
        lower.contains('/security') ||
        lower.contains('/settings')) {
      _push(context, const ProfilePage());
      return true;
    }
    return false;
  }

  static bool _openByType(BuildContext context, AppNotification item) {
    final type = (item.type ?? item.category ?? '').toLowerCase();
    return _openByCategory(context, type, item.category ?? '', {
      'resourceId': item.resourceId,
    });
  }

  static bool _openByCategory(
    BuildContext context,
    String type,
    String category,
    Map<String, dynamic> data,
  ) {
    final text = '$type $category'.toLowerCase();
    if (text.contains('loyalty')) {
      _push(context, const LoyaltyBenefitsPage());
      return true;
    }
    final publicId =
        data['resourceId']?.toString() ?? data['publicId']?.toString();
    if (_openMovieOrKidsTarget(context, text, data)) {
      return true;
    }
    if (text.contains('secure_shipment') ||
        text.contains('secure shipment') ||
        text.startsWith('secure_')) {
      if (publicId != null && publicId.isNotEmpty) {
        _push(context, SecureShipmentDetailPage(publicId: publicId));
      } else {
        _push(context, const SecureShipmentListPage());
      }
      return true;
    }
    if (text.contains('friend_') ||
        text.contains('kid_friend') ||
        text.contains('amistad')) {
      final friendshipId = int.tryParse(publicId ?? '');
      _push(
        context,
        FriendsPage(
          highlightFriendshipId: friendshipId != null && friendshipId > 0
              ? friendshipId
              : null,
        ),
      );
      return true;
    }
    if (text.contains('chat.message') ||
        text.contains('message.received') ||
        (text.contains('message') && text.contains('chat'))) {
      final conversationId =
          data['conversationId']?.toString() ??
          data['chatConversationId']?.toString() ??
          data['resourceId']?.toString();
      if (conversationId != null && conversationId.isNotEmpty) {
        _push(context, ChatConversationPage(conversationId: conversationId));
      } else {
        _push(context, const ChatInboxPage());
      }
      return true;
    }
    if (text.contains('nfc.kids.pending_parent') ||
        text.contains('nfc.kids.pending') ||
        text.contains('nfc kids')) {
      _push(context, const KidsNfcParentApprovalsPage());
      return true;
    }
    if (text.contains('nfc.kids.approved') ||
        text.contains('nfc.kids.rejected') ||
        text.contains('nfc.payment.succeeded')) {
      unawaited(_openNfcKidsResult(context));
      return true;
    }
    if (text.contains('commerce.auth.pending') ||
        text.contains('commerce.auth')) {
      _push(context, const KidsNfcParentApprovalsPage());
      return true;
    }
    if (text.contains('payment.pending_parent') ||
        text.contains('payment.requested') ||
        text.contains('payment_request') ||
        text.contains('pay_for_me') ||
        text.contains('paga por mi')) {
      if (['type', 'category', 'resourceType', 'deepLink'].any(
        (key) =>
            TransConectaScope.hidesNotification(data[key]?.toString() ?? ''),
      )) {
        return false;
      }
      if (FamilyPaymentNavigation.openFromPayload(context, data)) {
        return true;
      }
      _push(context, const PaymentRequestsPage());
      return true;
    }
    if (text.contains('approval.requested') ||
        text.contains('payment_approval') ||
        text.contains('payment.approved') ||
        text.contains('payment.rejected') ||
        text.contains('payment.completed') ||
        text.contains('card.added') ||
        text.contains('card.removed') ||
        text.contains('limits.updated') ||
        text.contains('rules.updated')) {
      if (['type', 'category', 'resourceType', 'deepLink'].any(
        (key) =>
            TransConectaScope.hidesNotification(data[key]?.toString() ?? ''),
      )) {
        return false;
      }
      if (FamilyPaymentNavigation.openFromPayload(context, data)) {
        return true;
      }
      _push(context, const PaymentRequestsPage());
      return true;
    }
    if (text.contains('vaku') ||
        text.contains('vakupli') ||
        text.contains('vacu')) {
      _push(context, const VakupliPage());
      return true;
    }
    if (text.contains('bonus_claimed') ||
        text.contains('bonus_redeemed') ||
        text.contains('bonus claimed') ||
        text.contains('bonus redeemed') ||
        text.contains('bono reclam') ||
        text.contains('bono redim')) {
      final bonusId = data['bonusId']?.toString();
      if (bonusId != null && bonusId.isNotEmpty) {
        _push(context, BonusDetailPage(bonusId: bonusId));
      } else {
        _push(context, const MyBonusesPage());
      }
      return true;
    }
    if (text.contains('ads_campaign_published') ||
        text.contains('campaign_published') ||
        text.contains('campana publicada') ||
        text.contains('nueva campana')) {
      _push(context, const BonusesCatalogPage());
      return true;
    }
    if (text.contains('wallet') ||
        text.contains('payment') ||
        text.contains('pago') ||
        text.contains('transfer') ||
        text.contains('nfc') ||
        text.contains('recharge') ||
        text.contains('recarga')) {
      _push(context, const WalletPage());
      return true;
    }
    if (text.contains('delivery') || text.contains('pedido')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Los domicilios de Trans Conecta ahora se piden en Ubitt.'),
        ),
      );
      return true;
    }
    if (text.contains('booking') ||
        text.contains('reserv') ||
        text.contains('reservation')) {
      _push(context, const ReservationsPage());
      return true;
    }
    if (text.contains('event') ||
        text.contains('ticket') ||
        text.contains('promo') ||
        text.contains('coupon') ||
        text.contains('reward')) {
      _push(context, const QrHubPage());
      return true;
    }
    if (text.contains('security') ||
        text.contains('seguridad') ||
        text.contains('login') ||
        text.contains('kyc')) {
      _push(context, const ProfilePage());
      return true;
    }
    return false;
  }

  static String? _segmentId(String path) {
    final parts = path.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    final id = parts.last;
    if (id.length > 128 ||
        !RegExp(r'^[a-zA-Z0-9._~-]+$').hasMatch(id) ||
        id == '.' ||
        id == '..') {
      return null;
    }
    return id;
  }

  static bool _isGuardedRouterPath(String path) {
    return path.startsWith('/movie-requests/') ||
        path.startsWith('/movie/qr/') ||
        path.startsWith('/movie/reservations/') ||
        path.startsWith('/master/') ||
        path.startsWith('/marketplace/') ||
        path.startsWith('/pay/') ||
        path.startsWith('/friends') ||
        path.startsWith('/commercial-trial') ||
        path == '/payment-link';
  }

  static bool _openMovieOrKidsTarget(
    BuildContext context,
    String text,
    Map<String, dynamic> data,
  ) {
    final requestId =
        data['movieRequestId']?.toString() ??
        data['requestId']?.toString() ??
        data['resourceId']?.toString();
    final reservationId =
        data['movieReservationId']?.toString() ??
        data['reservationId']?.toString();
    final conversationId =
        data['conversationId']?.toString() ??
        data['chatConversationId']?.toString();

    String? raw;
    if (text.contains('movie') && text.contains('chat')) {
      if (conversationId != null) raw = '/movie/chat/$conversationId';
    } else if (text.contains('movie') && text.contains('payment')) {
      if (reservationId != null) {
        raw = '/movie/reservations/$reservationId/payment';
      }
    } else if (text.contains('movie') && text.contains('qr')) {
      if (reservationId != null) raw = '/movie/qr/$reservationId';
    } else if (text.contains('movie') && text.contains('request')) {
      if (requestId != null) raw = '/movie/request/$requestId';
    } else if (text.contains('kids') && text.contains('device')) {
      final kidId =
          data['kidId']?.toString() ?? data['childProfileId']?.toString();
      if (kidId != null) raw = '/kids/device/$kidId';
    } else if (text.contains('kids') && text.contains('request')) {
      if (requestId != null) raw = '/kids/request/$requestId';
    }
    if (raw == null) return false;
    final path = NotificationDeepLinkParser.parse(raw);
    if (path == null || TransConectaScope.hidesPath(path)) return false;
    if (_isGuardedRouterPath(path)) {
      context.push(path);
    } else {
      _openPath(context, path, null);
    }
    return true;
  }

  static void _openBusinessPlace(BuildContext context, String businessId) {
    _push(
      context,
      PlaceDetailPage(
        place: HomePlace(
          id: businessId,
          name: 'Comercio',
          category: 'Negocio',
          rating: 0,
          priceLevel: '',
          distanceKm: 0,
          matchPercent: 0,
          imageUrl: '',
        ),
      ),
    );
  }

  static void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  static Future<void> _openNfcKidsResult(BuildContext context) async {
    final token = await getIt<SessionManager>().accessToken();
    final isKid =
        token != null && AuthTokenClaims.fromJwt(token).routeKind == 'Kid';
    if (!context.mounted) return;
    _push(context, isKid ? const KidWalletPage() : const UniversalNfcPayPage());
  }
}
