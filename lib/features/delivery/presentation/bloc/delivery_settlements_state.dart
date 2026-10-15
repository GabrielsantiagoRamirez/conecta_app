import '../../domain/entities/delivery_models.dart';

enum DeliverySettlementsStatus { initial, loading, loaded, failure }

class DeliverySettlementsState {
  const DeliverySettlementsState({
    this.status = DeliverySettlementsStatus.initial,
    this.items = const [],
    this.errorMessage,
  });

  final DeliverySettlementsStatus status;
  final List<DeliverySettlement> items;
  final String? errorMessage;

  bool get showSpinner =>
      status == DeliverySettlementsStatus.initial ||
      status == DeliverySettlementsStatus.loading;

  DeliverySettlementsState copyWith({
    DeliverySettlementsStatus? status,
    List<DeliverySettlement>? items,
    String? errorMessage,
    bool clearError = false,
  }) => DeliverySettlementsState(
    status: status ?? this.status,
    items: items ?? this.items,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );
}
