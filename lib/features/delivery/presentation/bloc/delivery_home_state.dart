import '../../domain/entities/delivery_models.dart';

enum DeliveryHomeStatus { initial, loading, loaded, failure }

class DeliveryHomeNotice {
  const DeliveryHomeNotice({required this.nonce, required this.message});

  final int nonce;
  final String message;
}

class DeliveryHomeState {
  const DeliveryHomeState({
    this.status = DeliveryHomeStatus.initial,
    this.profile,
    this.errorMessage,
    this.acting = false,
    this.notice,
  });

  final DeliveryHomeStatus status;
  final DeliveryProfile? profile;
  final String? errorMessage;
  final bool acting;
  final DeliveryHomeNotice? notice;

  bool get loading =>
      status == DeliveryHomeStatus.initial ||
      status == DeliveryHomeStatus.loading;

  DeliveryHomeState copyWith({
    DeliveryHomeStatus? status,
    DeliveryProfile? profile,
    bool clearProfile = false,
    String? errorMessage,
    bool clearError = false,
    bool? acting,
    DeliveryHomeNotice? notice,
  }) => DeliveryHomeState(
    status: status ?? this.status,
    profile: clearProfile ? null : profile ?? this.profile,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    acting: acting ?? this.acting,
    notice: notice ?? this.notice,
  );
}
