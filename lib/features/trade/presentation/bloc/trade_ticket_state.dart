import 'package:equatable/equatable.dart';

import '../../../portfolio/domain/entities/order.dart';

/// unavailable: the portfolio could not be read, so trading is disabled.
enum TradeTicketStatus { initial, ready, submitting, success, unavailable }

final class TradeTicketState extends Equatable {
  const TradeTicketState({
    this.status = TradeTicketStatus.initial,
    this.symbol = '',
    this.side = OrderSide.buy,
    this.quantity,
    this.cashPaise = 0,
    this.ownedQuantity = 0,
    this.executedOrder,
    this.errorMessage,
  });

  final TradeTicketStatus status;
  final String symbol;
  final OrderSide side;

  /// The typed quantity, or null if the field is empty or not a whole number.
  final int? quantity;

  /// Available cash, read once when the ticket opened.
  final int cashPaise;

  /// Shares of [symbol] owned, read once when the ticket opened.
  final int ownedQuantity;

  final Order? executedOrder;

  /// Message for the last failed submit, or why trading is unavailable.
  final String? errorMessage;

  /// Why the typed quantity cannot be used, or null. Needs no price, so it is
  /// also checked before submitting.
  String? get quantityMessage {
    final quantity = this.quantity;
    if (quantity == null) return 'Enter a quantity';
    if (quantity < 1) return 'Quantity must be at least 1';
    if (quantity > Order.maxQuantity) return 'Quantity is too large';
    return null;
  }

  /// Why the order cannot be placed at the live [pricePaise], or null if it
  /// can. Only a hint for the page; PlaceOrderUseCase checks again on submit.
  String? validationMessageAt(int pricePaise) {
    final quantityMessage = this.quantityMessage;
    if (quantityMessage != null) return quantityMessage;

    final quantity = this.quantity!;
    switch (side) {
      case OrderSide.buy:
        if (quantity * pricePaise > cashPaise) return 'Insufficient funds';
      case OrderSide.sell:
        if (ownedQuantity == 0) return 'You do not own any $symbol shares';
        if (quantity > ownedQuantity) {
          return 'You own only $ownedQuantity $symbol shares';
        }
    }
    return null;
  }

  TradeTicketState copyWith({
    TradeTicketStatus? status,
    String? symbol,
    OrderSide? side,
    int? quantity,
    bool clearQuantity = false,
    int? cashPaise,
    int? ownedQuantity,
    Order? executedOrder,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return TradeTicketState(
      status: status ?? this.status,
      symbol: symbol ?? this.symbol,
      side: side ?? this.side,
      quantity: clearQuantity ? null : quantity ?? this.quantity,
      cashPaise: cashPaise ?? this.cashPaise,
      ownedQuantity: ownedQuantity ?? this.ownedQuantity,
      executedOrder: executedOrder ?? this.executedOrder,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    symbol,
    side,
    quantity,
    cashPaise,
    ownedQuantity,
    executedOrder,
    errorMessage,
  ];
}
