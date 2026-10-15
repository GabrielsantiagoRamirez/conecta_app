import 'dart:async';

import '../../../place_detail/data/business_detail_repository.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';

sealed class OrderCheckoutEvent {
  const OrderCheckoutEvent();
}

final class OrderCheckoutQuoteRequested extends OrderCheckoutEvent {
  const OrderCheckoutQuoteRequested({
    required this.businessId,
    required this.businessName,
    required this.items,
    required this.latitude,
    required this.longitude,
    required this.products,
    this.availability,
  });

  final String businessId;
  final String businessName;
  final List<DeliveryOrderItemRequest> items;
  final double latitude;
  final double longitude;
  final List<BusinessProduct> products;
  final DeliveryAvailability? availability;
}

final class OrderCheckoutFulfillmentSelected extends OrderCheckoutEvent {
  const OrderCheckoutFulfillmentSelected(this.fulfillment);

  final OrderFulfillmentType fulfillment;
}

final class OrderCheckoutSubmitted extends OrderCheckoutEvent {
  OrderCheckoutSubmitted({
    required this.businessId,
    required this.fulfillment,
    required this.items,
    required this.latitude,
    required this.longitude,
    required this.legacyDeliveryContract,
    this.deliveryAddress,
    this.notes,
    this.childProfileId,
    this.recipientUserId,
    this.recipientCiervoUserCode,
    this.useRecipientDefaultAddress = false,
    Completer<DeliveryOrder>? completer,
  }) : completer = completer ?? Completer<DeliveryOrder>();

  final String businessId;
  final OrderFulfillmentType fulfillment;
  final List<DeliveryOrderItemRequest> items;
  final double latitude;
  final double longitude;
  final bool legacyDeliveryContract;
  final String? deliveryAddress;
  final String? notes;
  final String? childProfileId;
  final int? recipientUserId;
  final String? recipientCiervoUserCode;
  final bool useRecipientDefaultAddress;
  final Completer<DeliveryOrder> completer;
}
