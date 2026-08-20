import 'package:ciervo_clud/core/platform/platform_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'preview maps authorization steps without inventing risk in the app',
    () {
      final preview = PlatformOperationPreview.fromJson({
        'type': 'TRANSFER',
        'riskLevel': 'MEDIUM',
        'riskScore': 0,
        'blocked': false,
        'authorizationSteps': ['PIN_REQUIRED', 'OTP_REQUIRED'],
        'requiresPin': true,
        'requiresOtp': true,
        'requiresBiometric': false,
        'requiresDeviceConfirmation': false,
      });

      expect(preview.requiresPin, isTrue);
      expect(preview.blocked, isFalse);
      expect(preview.authorizationSteps, ['PIN_REQUIRED', 'OTP_REQUIRED']);
    },
  );

  test('BLOCKED step marks the operation as blocked', () {
    final preview = PlatformOperationPreview.fromJson({
      'type': 'TRANSFER',
      'riskLevel': 'HIGH',
      'blocked': false,
      'authorizationSteps': ['BLOCKED'],
    });

    expect(preview.blocked, isTrue);
  });

  test('identity me parses Kids approval permission', () {
    final identity = PlatformIdentity.fromJson({
      'userId': 123,
      'ciervoUserCode': 'CIERVO-81935499',
      'username': 'gabriel',
      'accountKind': 'client',
      'roleId': 1,
      'countryCode': 'CO',
      'isKid': false,
      'isPrimaryGuardian': false,
      'permissions': ['VIEW_BALANCE', 'APPROVE_KIDS_PAYMENTS'],
    });

    expect(identity.canApproveKidsPayments, isTrue);
    expect(identity.isKid, isFalse);
  });
}
