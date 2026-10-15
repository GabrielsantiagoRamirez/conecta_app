sealed class DeliveryApplyEvent {
  const DeliveryApplyEvent();
}

final class DeliveryApplyStarted extends DeliveryApplyEvent {
  const DeliveryApplyStarted();
}

final class DeliveryApplySubmitted extends DeliveryApplyEvent {
  const DeliveryApplySubmitted({
    required this.birthDate,
    required this.documentType,
    required this.documentNumber,
    required this.phone,
    required this.vehicleType,
    required this.vehiclePhotoPath,
    required this.vehiclePhotoName,
    required this.needsPlate,
    required this.needsBrandModel,
    this.plate,
    this.brand,
    this.model,
    this.color,
  });

  final DateTime birthDate;
  final String documentType;
  final String documentNumber;
  final String phone;
  final String vehicleType;
  final String vehiclePhotoPath;
  final String vehiclePhotoName;
  final bool needsPlate;
  final bool needsBrandModel;
  final String? plate;
  final String? brand;
  final String? model;
  final String? color;
}
