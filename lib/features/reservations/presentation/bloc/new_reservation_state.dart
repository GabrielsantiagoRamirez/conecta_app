import '../../data/booking_repository.dart';

enum NewReservationStatus { initial, loading, loaded, empty, failure }

class NewReservationState {
  const NewReservationState({
    this.status = NewReservationStatus.initial,
    this.items = const [],
    this.errorMessage,
  });

  final NewReservationStatus status;
  final List<ReservableBusinessCatalogItem> items;
  final String? errorMessage;
}
