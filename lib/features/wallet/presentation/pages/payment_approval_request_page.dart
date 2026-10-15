import 'package:flutter/material.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/session/auth_token_claims.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../shared/widgets/ciervo_loading_state.dart';
import '../../../kid_pay_for_me/presentation/pages/kid_pay_for_me_request_page.dart';
import '../../../kids/presentation/pages/guardian_pay_for_me_page.dart';

/// Autorizarme: el menor solicita; el tutor ve y aprueba solicitudes.
class PaymentApprovalRequestPage extends StatefulWidget {
  const PaymentApprovalRequestPage({
    this.chatConversationId,
    this.businessId,
    super.key,
  });

  final String? chatConversationId;
  final int? businessId;

  @override
  State<PaymentApprovalRequestPage> createState() =>
      _PaymentApprovalRequestPageState();
}

class _PaymentApprovalRequestPageState
    extends State<PaymentApprovalRequestPage> {
  bool? _isKid;

  @override
  void initState() {
    super.initState();
    _resolveRole();
  }

  Future<void> _resolveRole() async {
    final tokens = await getIt<SessionManager>().tokens();
    final token = tokens?.accessToken;
    final isKid =
        token != null &&
        token.isNotEmpty &&
        AuthTokenClaims.fromJwt(token).routeKind == 'Kid';
    if (!mounted) return;
    setState(() => _isKid = isKid);
  }

  @override
  Widget build(BuildContext context) {
    if (_isKid == null) {
      return const Scaffold(
        body: CiervoLoadingState(itemCount: 3),
      );
    }
    if (_isKid == true) {
      return KidPayForMeRequestPage(
        businessId: widget.businessId?.toString(),
      );
    }
    return const GuardianPayForMePage();
  }
}
