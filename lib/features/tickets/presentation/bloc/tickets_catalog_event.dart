import '../../domain/models/ticket_models.dart';

sealed class TicketsCatalogEvent {
  const TicketsCatalogEvent();
}

final class TicketsCatalogLoad extends TicketsCatalogEvent {
  const TicketsCatalogLoad({this.category, this.country, this.city});

  final TicketEventCategory? category;
  final String? country;
  final String? city;
}
