import 'package:equatable/equatable.dart';

import '../exceptions/trade_exception.dart';

enum OrderSide { buy, sell }

/// One executed market order; rejected orders are never stored.
///
/// Invalid values throw: [TradeException] for the user's quantity,
/// [ArgumentError] for values supplied by the app.
class Order extends Equatable {
  Order({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.pricePaise,
    required this.executedAt,
  }) {
    if (quantity < 1) {
      throw const TradeException('Quantity must be at least 1');
    }
    if (quantity > maxQuantity) {
      throw const TradeException('Quantity is too large');
    }
    if (id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (symbol.isEmpty) {
      throw ArgumentError.value(symbol, 'symbol', 'must not be empty');
    }
    if (pricePaise <= 0) {
      throw ArgumentError.value(pricePaise, 'pricePaise', 'must be positive');
    }
  }

  /// The largest quantity one order may have (7 digits). It keeps the order
  /// value, quantity × price, far inside the range of an int.
  static const maxQuantity = 9999999;

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;

  /// The latest market price when the order was placed.
  final int pricePaise;
  final DateTime executedAt;

  int get valuePaise => quantity * pricePaise;

  @override
  List<Object?> get props => [
    id,
    symbol,
    side,
    quantity,
    pricePaise,
    executedAt,
  ];
}
