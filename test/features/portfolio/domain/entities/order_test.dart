import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/trade_exception.dart';

void main() {
  Order order({
    String id = 'o1',
    String symbol = 'TCS',
    int quantity = 3,
    int pricePaise = 10005,
  }) {
    return Order(
      id: id,
      symbol: symbol,
      side: OrderSide.buy,
      quantity: quantity,
      pricePaise: pricePaise,
      executedAt: DateTime(2026, 12, 2, 10),
    );
  }

  Matcher tradeException(String message) => throwsA(
    isA<TradeException>().having((e) => e.message, 'message', message),
  );

  test('quantity must be from 1 to the maximum', () {
    expect(
      () => order(quantity: 0),
      tradeException('Quantity must be at least 1'),
    );
    expect(order(quantity: Order.maxQuantity).quantity, 9999999);
    expect(
      () => order(quantity: Order.maxQuantity + 1),
      tradeException('Quantity is too large'),
    );
  });

  test('an empty id or symbol, or a non-positive price, is a programming '
      'error', () {
    expect(() => order(id: ''), throwsArgumentError);
    expect(() => order(symbol: ''), throwsArgumentError);
    expect(() => order(pricePaise: 0), throwsArgumentError);
  });
}
