import '../../../wallet/presentation/widgets/transfer_directory_actions.dart';
import '../../domain/entities/pin_p2p_result.dart';

enum PinP2PEffect { none, verified, paid, failed }

class PinP2PState {
  const PinP2PState({
    this.busy = false,
    this.verifyMessage,
    this.errorMessage,
    this.payerLabel,
    this.directoryAction = TransferDirectoryAction.scanQr,
    this.lastPay,
    this.effect = PinP2PEffect.none,
    this.effectSerial = 0,
  });

  final bool busy;
  final String? verifyMessage;
  final String? errorMessage;
  final String? payerLabel;
  final TransferDirectoryAction? directoryAction;
  final PinP2PPayResult? lastPay;
  final PinP2PEffect effect;
  final int effectSerial;

  PinP2PState copyWith({
    bool? busy,
    String? verifyMessage,
    bool clearVerify = false,
    String? errorMessage,
    bool clearError = false,
    String? payerLabel,
    bool clearPayer = false,
    TransferDirectoryAction? directoryAction,
    PinP2PPayResult? lastPay,
    PinP2PEffect? effect,
    int? effectSerial,
  }) {
    return PinP2PState(
      busy: busy ?? this.busy,
      verifyMessage: clearVerify ? null : verifyMessage ?? this.verifyMessage,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      payerLabel: clearPayer ? null : payerLabel ?? this.payerLabel,
      directoryAction: directoryAction ?? this.directoryAction,
      lastPay: lastPay ?? this.lastPay,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}
