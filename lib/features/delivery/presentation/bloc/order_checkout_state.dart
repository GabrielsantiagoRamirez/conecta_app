import '../../domain/entities/delivery_models.dart';

class OrderCheckoutState {
  const OrderCheckoutState({
    this.fulfillment,
    this.quote,
    this.quoting = false,
    this.quoteError,
    this.legacyDeliveryOnly = false,
    this.submitting = false,
  });

  final OrderFulfillmentType? fulfillment;
  final OrderQuote? quote;
  final bool quoting;
  final String? quoteError;
  final bool legacyDeliveryOnly;
  final bool submitting;

  OrderQuoteOption? get selectedOption {
    final current = quote;
    final type = fulfillment;
    if (current == null || type == null) return null;
    return current.optionFor(type);
  }

  OrderCheckoutState copyWith({
    OrderFulfillmentType? fulfillment,
    bool clearFulfillment = false,
    OrderQuote? quote,
    bool clearQuote = false,
    bool? quoting,
    String? quoteError,
    bool clearQuoteError = false,
    bool? legacyDeliveryOnly,
    bool? submitting,
  }) => OrderCheckoutState(
    fulfillment: clearFulfillment ? null : fulfillment ?? this.fulfillment,
    quote: clearQuote ? null : quote ?? this.quote,
    quoting: quoting ?? this.quoting,
    quoteError: clearQuoteError ? null : quoteError ?? this.quoteError,
    legacyDeliveryOnly: legacyDeliveryOnly ?? this.legacyDeliveryOnly,
    submitting: submitting ?? this.submitting,
  );
}
