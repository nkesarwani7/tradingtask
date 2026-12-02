import 'package:equatable/equatable.dart';

import '../exceptions/trade_exception.dart';
import 'holding.dart';
import 'order.dart';

/// Everything the user owns: cash, holdings and the history of executed
/// orders. The three are kept together because one order changes all of
/// them, and they must always change together.
///
/// Immutable: [execute] returns a new Portfolio.
class Portfolio extends Equatable {
  Portfolio({
    required this.cashPaise,
    required List<Holding> holdings,
    required List<Order> orders,
  }) : holdings = List.unmodifiable(holdings),
       orders = List.unmodifiable(orders) {
    if (cashPaise < 0) {
      throw ArgumentError.value(cashPaise, 'cashPaise', 'must not be negative');
    }
    final symbols = <String>{};
    for (final holding in this.holdings) {
      if (!symbols.add(holding.symbol)) {
        throw ArgumentError('Duplicate holding: ${holding.symbol}');
      }
    }
    final orderIds = <String>{};
    for (final order in this.orders) {
      if (!orderIds.add(order.id)) {
        throw ArgumentError('Duplicate order id: ${order.id}');
      }
    }
  }

  /// The wallet balance for a new user: ₹10,00,000.
  static const startingCashPaise = 100000000;

  factory Portfolio.initial() {
    return Portfolio(
      cashPaise: startingCashPaise,
      holdings: const [],
      orders: const [],
    );
  }

  final int cashPaise;

  /// In the order the stocks were first bought.
  final List<Holding> holdings;

  /// Newest first.
  final List<Order> orders;

  Holding? holdingOf(String symbol) {
    for (final holding in holdings) {
      if (holding.symbol == symbol) return holding;
    }
    return null;
  }

  int quantityOf(String symbol) => holdingOf(symbol)?.quantity ?? 0;

  /// Applies an executed [order] and returns the resulting portfolio, with
  /// cash, holdings and order history all updated together.
  ///
  /// Throws a [TradeException] (not enough cash or shares); nothing is
  /// changed.
  Portfolio execute(Order order) {
    return switch (order.side) {
      OrderSide.buy => _executeBuy(order),
      OrderSide.sell => _executeSell(order),
    };
  }

  Portfolio _executeBuy(Order order) {
    if (order.valuePaise > cashPaise) {
      throw const TradeException('Insufficient funds');
    }

    final existing = holdingOf(order.symbol);
    final Holding updated;
    if (existing == null) {
      updated = Holding(
        symbol: order.symbol,
        quantity: order.quantity,
        totalInvestedPaise: order.valuePaise,
      );
    } else {
      updated = existing.buy(order.quantity, order.pricePaise);
    }

    return Portfolio(
      cashPaise: cashPaise - order.valuePaise,
      holdings: existing == null
          ? [...holdings, updated] // a new stock goes at the end
          : _replaceHolding(order.symbol, updated),
      orders: [order, ...orders],
    );
  }

  Portfolio _executeSell(Order order) {
    final owned = quantityOf(order.symbol);
    if (owned == 0) {
      throw TradeException('You do not own any ${order.symbol} shares');
    }
    if (order.quantity > owned) {
      throw TradeException('You own only $owned ${order.symbol} shares');
    }

    // Null when every share is sold: the holding is then removed.
    final updated = holdingOf(order.symbol)!.sell(order.quantity);

    return Portfolio(
      cashPaise: cashPaise + order.valuePaise,
      holdings: _replaceHolding(order.symbol, updated),
      orders: [order, ...orders],
    );
  }

  /// The holdings with the one for [symbol] replaced by [updated] in the
  /// same position, or removed when [updated] is null.
  List<Holding> _replaceHolding(String symbol, Holding? updated) {
    return [
      for (final holding in holdings)
        // `?updated` adds the updated holding only when it is not null.
        if (holding.symbol != symbol) holding else ?updated,
    ];
  }

  @override
  List<Object?> get props => [cashPaise, holdings, orders];
}
