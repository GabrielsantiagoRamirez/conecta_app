import '../../domain/models/ticket_models.dart';

enum TicketsCatalogStatus { initial, loading, loaded, empty, failure }

class TicketsCatalogState {
  const TicketsCatalogState({
    this.status = TicketsCatalogStatus.initial,
    this.category,
    this.country,
    this.city,
    this.events = const [],
    this.highlights = const [],
    this.nearby = const [],
    this.recommended = const [],
    this.errorMessage,
  });

  final TicketsCatalogStatus status;
  final TicketEventCategory? category;
  final String? country;
  final String? city;
  final List<TicketEventSummary> events;
  final List<TicketEventSummary> highlights;
  final List<TicketEventSummary> nearby;
  final List<TicketEventSummary> recommended;
  final String? errorMessage;

  bool get isEmpty =>
      events.isEmpty &&
      highlights.isEmpty &&
      nearby.isEmpty &&
      recommended.isEmpty;
}
