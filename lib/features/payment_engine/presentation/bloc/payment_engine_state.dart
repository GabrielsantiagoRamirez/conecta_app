import '../../../wallet/presentation/widgets/transfer_directory_actions.dart';
import '../../domain/payment_engine_models.dart';

enum PaymentEngineStatus { initial, loading, ready, failure }

enum PaymentEngineEffect {
  none,
  resolved,
  created,
  paid,
  authorized,
  rejected,
  cancelled,
  amountUpdated,
  failed,
}

class PaymentEngineState {
  const PaymentEngineState({
    this.status = PaymentEngineStatus.initial,
    this.busy = false,
    this.inbox = const [],
    this.authorizations = const [],
    this.sent = const [],
    this.request,
    this.errorMessage,
    this.mode = 4,
    this.generatePin = true,
    this.directoryAction = TransferDirectoryAction.search,
    this.payerLabel,
    this.effect = PaymentEngineEffect.none,
    this.effectSerial = 0,
  });

  final PaymentEngineStatus status;
  final bool busy;
  final List<PaymentEngineRequest> inbox;
  final List<PaymentEngineRequest> authorizations;
  final List<PaymentEngineRequest> sent;
  final PaymentEngineRequest? request;
  final String? errorMessage;
  final int mode;
  final bool generatePin;
  final TransferDirectoryAction directoryAction;
  final String? payerLabel;
  final PaymentEngineEffect effect;
  final int effectSerial;

  PaymentEngineState copyWith({
    PaymentEngineStatus? status,
    bool? busy,
    List<PaymentEngineRequest>? inbox,
    List<PaymentEngineRequest>? authorizations,
    List<PaymentEngineRequest>? sent,
    PaymentEngineRequest? request,
    String? errorMessage,
    bool clearError = false,
    int? mode,
    bool? generatePin,
    TransferDirectoryAction? directoryAction,
    String? payerLabel,
    bool clearPayerLabel = false,
    PaymentEngineEffect? effect,
    int? effectSerial,
  }) {
    return PaymentEngineState(
      status: status ?? this.status,
      busy: busy ?? this.busy,
      inbox: inbox ?? this.inbox,
      authorizations: authorizations ?? this.authorizations,
      sent: sent ?? this.sent,
      request: request ?? this.request,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      mode: mode ?? this.mode,
      generatePin: generatePin ?? this.generatePin,
      directoryAction: directoryAction ?? this.directoryAction,
      payerLabel: clearPayerLabel ? null : payerLabel ?? this.payerLabel,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}
