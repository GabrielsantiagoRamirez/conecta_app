import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../data/repositories/kids_v2_repositories.dart';
import '../../domain/models/kids_v2_models.dart';

class KidsShieldState {
  const KidsShieldState({
    required this.resourceId,
    required this.decision,
    this.attemptRegistered = false,
    this.message,
  });

  final String resourceId;
  final ShieldDecision decision;
  final bool attemptRegistered;
  final String? message;

  String get paymentSessionId => resourceId;
  bool get rejected => decision.rejected;
  bool get canRequest => decision.canRequest;
}

class KidsShieldController {
  const KidsShieldController(this._repository);

  final KidsRepository _repository;

  Future<Result<KidsShieldState>> validate(String paymentSessionId) async {
    final result = await _repository.validateShield(
      KidsRulesValidateRequest(paymentSessionId),
    );
    return result.when(
      success: (decision) =>
          _finalize(resourceId: paymentSessionId, decision: decision),
      failure: (error) async => Failure(error),
    );
  }

  Future<Result<KidsShieldState>> previewPaymentRequest({
    required int commerceId,
    required double amount,
    required String currency,
    required double latitude,
    required double longitude,
  }) async {
    final result = await _repository.previewPaymentRequest(
      KidsShieldPreviewRequest(
        commerceId: commerceId,
        amount: amount,
        currency: currency,
        latitude: latitude,
        longitude: longitude,
      ),
    );
    return result.when(
      success: (decision) =>
          _finalize(resourceId: '$commerceId', decision: decision),
      failure: (error) async => Failure(error),
    );
  }

  Future<Result<KidsShieldState>> _finalize({
    required String resourceId,
    required ShieldDecision decision,
  }) async {
    if (!decision.rejected && !decision.isCriticalRejection) {
      return Success(
        KidsShieldState(resourceId: resourceId, decision: decision),
      );
    }

    final attempt = await _repository.registerSecurityAttempt(
      KidSecurityAttemptRequest(
        resourceId: resourceId,
        reasonCode:
            decision.errorCode ?? decision.ruleMatched ?? decision.reason,
      ),
    );
    return attempt.when(
      success: (_) => Success(
        KidsShieldState(
          resourceId: resourceId,
          decision: decision,
          attemptRegistered: true,
          message: decision.uiMessage,
        ),
      ),
      failure: (error) => Success(
        KidsShieldState(
          resourceId: resourceId,
          decision: decision,
          message:
              'La operación fue rechazada. ${UserErrorMessage.from(error)}',
        ),
      ),
    );
  }
}
