import 'package:ciervo_clud/core/config/trans_conecta_scope.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hides different entry points to retired modules', () {
    for (final path in [
      '/kid-login',
      '/master/payment-requests',
      '/business/nfc',
      '/movies/42/showtimes',
      '/secure-shipments/42',
      '/promotions/coupons/42',
    ]) {
      expect(TransConectaScope.hidesPath(path), isTrue, reason: path);
    }

    for (final kind in [
      'movie_request_approved',
      'nfc.kids.pending',
      'LoyaltyBenefit',
    ]) {
      expect(TransConectaScope.hidesNotification(kind), isTrue, reason: kind);
    }
  });

  test('preserves routes for the public Trans Conecta experience', () {
    for (final path in [
      '/login',
      '/pay/example-token',
      '/tickets/wallet/42',
      '/marketplace/orders',
      '/reservations/42',
      '/chat/conversations/42',
    ]) {
      expect(TransConectaScope.hidesPath(path), isFalse, reason: path);
    }
    expect(
      TransConectaScope.hidesNotification('wallet_transfer_received'),
      isFalse,
    );
  });
}
