import '../../domain/entities/ciervo_pin.dart';
import '../../domain/entities/durable_user_pin.dart';

enum PinsStatus { initial, loading, ready, failure }

enum PinsEffect { none, failed, cancelled, created }

class PinsState {
  const PinsState({
    this.status = PinsStatus.initial,
    this.pins = const [],
    this.durablePin,
    this.rotating = false,
    this.errorMessage,
    this.effect = PinsEffect.none,
    this.effectSerial = 0,
  });

  final PinsStatus status;
  final List<CiervoPin> pins;
  final DurableUserPin? durablePin;
  final bool rotating;
  final String? errorMessage;
  final PinsEffect effect;
  final int effectSerial;

  PinsState copyWith({
    PinsStatus? status,
    List<CiervoPin>? pins,
    DurableUserPin? durablePin,
    bool clearDurable = false,
    bool? rotating,
    String? errorMessage,
    bool clearError = false,
    PinsEffect? effect,
    int? effectSerial,
  }) {
    return PinsState(
      status: status ?? this.status,
      pins: pins ?? this.pins,
      durablePin: clearDurable ? null : durablePin ?? this.durablePin,
      rotating: rotating ?? this.rotating,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      effect: effect ?? this.effect,
      effectSerial: effectSerial ?? this.effectSerial,
    );
  }
}
