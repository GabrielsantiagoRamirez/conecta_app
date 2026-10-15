import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/user_error_message.dart';
import '../../../place_detail/data/business_detail_repository.dart';
import '../../domain/entities/delivery_models.dart';
import '../../domain/repositories/delivery_repository.dart';
import 'order_checkout_event.dart';
import 'order_checkout_state.dart';

export 'order_checkout_event.dart';
export 'order_checkout_state.dart';

class OrderCheckoutBloc extends Bloc<OrderCheckoutEvent, OrderCheckoutState> {
  OrderCheckoutBloc(
    this._repository, {
    OrderFulfillmentType? initialFulfillment,
  }) : super(OrderCheckoutState(fulfillment: initialFulfillment)) {
    on<OrderCheckoutQuoteRequested>(_onQuote, transformer: restartable());
    on<OrderCheckoutFulfillmentSelected>(_onFulfillment);
    on<OrderCheckoutSubmitted>(_onSubmit, transformer: droppable());
  }

  final DeliveryRepository _repository;

  void _onFulfillment(
    OrderCheckoutFulfillmentSelected event,
    Emitter<OrderCheckoutState> emit,
  ) {
    emit(state.copyWith(fulfillment: event.fulfillment));
  }

  Future<void> _onQuote(
    OrderCheckoutQuoteRequested event,
    Emitter<OrderCheckoutState> emit,
  ) async {
    if (event.items.isEmpty) {
      emit(
        state.copyWith(clearQuote: true, clearQuoteError: true, quoting: false),
      );
      return;
    }

    emit(state.copyWith(quoting: true, clearQuoteError: true));
    final result = await _repository.orderQuote(
      businessId: event.businessId,
      items: event.items,
      latitude: event.latitude,
      longitude: event.longitude,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (quote) {
        var fulfillment = state.fulfillment;
        final pickupOk = quote.pickup?.available == true;
        final deliveryOk = quote.delivery?.available == true;
        if (fulfillment == null) {
          fulfillment = deliveryOk
              ? OrderFulfillmentType.delivery
              : pickupOk
              ? OrderFulfillmentType.pickup
              : null;
        } else if (fulfillment == OrderFulfillmentType.delivery &&
            !deliveryOk) {
          fulfillment = pickupOk ? OrderFulfillmentType.pickup : null;
        } else if (fulfillment == OrderFulfillmentType.pickup && !pickupOk) {
          fulfillment = deliveryOk ? OrderFulfillmentType.delivery : null;
        }
        emit(
          state.copyWith(
            quote: quote,
            fulfillment: fulfillment,
            clearFulfillment: fulfillment == null,
            quoting: false,
            legacyDeliveryOnly: false,
          ),
        );
      },
      failure: (error) {
        if (error is AppException &&
            error.code == 'order_quote_unavailable' &&
            event.availability != null) {
          final quote = _buildLegacyQuote(
            event.items,
            event.availability!,
            businessId: event.businessId,
            businessName: event.businessName,
            products: event.products,
          );
          emit(
            state.copyWith(
              legacyDeliveryOnly: true,
              quote: quote,
              fulfillment: OrderFulfillmentType.delivery,
              quoting: false,
              clearQuoteError: true,
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            quoteError: UserErrorMessage.from(error),
            quoting: false,
          ),
        );
      },
    );
  }

  Future<void> _onSubmit(
    OrderCheckoutSubmitted event,
    Emitter<OrderCheckoutState> emit,
  ) async {
    try {
      emit(state.copyWith(submitting: true));
      final result = await _repository.createCustomerOrder(
        businessId: event.businessId,
        fulfillmentType: event.fulfillment,
        items: event.items,
        deliveryAddress: event.deliveryAddress,
        latitude: event.latitude,
        longitude: event.longitude,
        notes: event.notes,
        childProfileId: event.childProfileId,
        recipientUserId: event.recipientUserId,
        recipientCiervoUserCode: event.recipientCiervoUserCode,
        useRecipientDefaultAddress: event.useRecipientDefaultAddress,
        legacyDeliveryContract: event.legacyDeliveryContract,
      );
      if (isClosed || emit.isDone) {
        _fail(event, Exception('cancelled'));
        return;
      }
      result.when(
        success: (value) {
          emit(state.copyWith(submitting: false));
          if (!event.completer.isCompleted) event.completer.complete(value);
        },
        failure: (error) {
          emit(state.copyWith(submitting: false));
          _fail(event, Exception(UserErrorMessage.from(error)));
        },
      );
    } catch (error) {
      if (!isClosed && !emit.isDone) {
        emit(state.copyWith(submitting: false));
      }
      _fail(event, error);
    }
  }

  void _fail(OrderCheckoutSubmitted event, Object error) {
    if (!event.completer.isCompleted) event.completer.completeError(error);
  }

  OrderQuote _buildLegacyQuote(
    List<DeliveryOrderItemRequest> items,
    DeliveryAvailability availability, {
    required String businessId,
    required String businessName,
    required List<BusinessProduct> products,
  }) {
    final currency = availability.currency ?? 'COP';
    num subtotal = 0;
    final quoteItems = <OrderQuoteItem>[];
    for (final item in items) {
      final product = products
          .where((candidate) => candidate.id == item.productId)
          .firstOrNull;
      if (product == null) continue;
      final lineTotal = product.price * item.quantity;
      subtotal += lineTotal;
      quoteItems.add(
        OrderQuoteItem(
          productId: product.id,
          productName: product.name,
          quantity: item.quantity,
          unitPrice: product.price,
          totalPrice: lineTotal,
        ),
      );
    }
    final deliveryFee = availability.estimatedDeliveryFee ?? 0;
    return OrderQuote(
      businessId: businessId,
      businessName: businessName,
      delivery: OrderQuoteOption(
        fulfillmentType: OrderFulfillmentType.delivery,
        available: availability.deliveryAvailable,
        reason: availability.message,
        productSubtotal: subtotal,
        deliveryFee: deliveryFee,
        total: subtotal + deliveryFee,
        currency: currency,
        items: quoteItems,
      ),
    );
  }
}
