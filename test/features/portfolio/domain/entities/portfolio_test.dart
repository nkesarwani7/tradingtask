import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/features/portfolio/domain/entities/holding.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/entities/portfolio.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/trade_exception.dart';

void main() {
  var nextId = 0;

  Order order(OrderSide side, String symbol, int quantity, int pricePaise) {
    nextId++;
    return Order(
      id: 'o$nextId',
      symbol: symbol,
      side: side,
      quantity: quantity,
      pricePaise: pricePaise,
      executedAt: DateTime(2026, 12, 2, 10, nextId),
    );
  }

  Order buy(String symbol, int quantity, int pricePaise) =>
      order(OrderSide.buy, symbol, quantity, pricePaise);

  Order sell(String symbol, int quantity, int pricePaise) =>
      order(OrderSide.sell, symbol, quantity, pricePaise);

  Portfolio portfolio({
    int cashPaise = 1000000,
    List<Holding> holdings = const [],
    List<Order> orders = const [],
  }) {
    return Portfolio(cashPaise: cashPaise, holdings: holdings, orders: orders);
  }

  Matcher tradeException(String message) => throwsA(
    isA<TradeException>().having((e) => e.message, 'message', message),
  );

  test('the initial portfolio has ₹10,00,000, no holdings and no orders', () {
    final initial = Portfolio.initial();

    expect(initial.cashPaise, 100000000);
    expect(initial.holdings, isEmpty);
    expect(initial.orders, isEmpty);
  });

  test('the constructor rejects negative cash, duplicate holdings and '
      'duplicate order ids', () {
    final tcs = Holding(symbol: 'TCS', quantity: 1, totalInvestedPaise: 100);
    final first = buy('TCS', 1, 100);

    expect(() => portfolio(cashPaise: -1), throwsArgumentError);
    expect(() => portfolio(holdings: [tcs, tcs]), throwsArgumentError);
    expect(() => portfolio(orders: [first, first]), throwsArgumentError);
  });

  test('holdings and orders are read-only copies', () {
    final source = <Order>[buy('TCS', 1, 100)];
    final result = portfolio(orders: source);

    source.add(buy('INFY', 1, 100));

    expect(result.orders, hasLength(1));
    expect(() => result.orders.add(buy('LT', 1, 100)), throwsUnsupportedError);
    expect(() => result.holdings.clear(), throwsUnsupportedError);
  });

  group('buy', () {
    test('debits the exact order value and creates a holding', () {
      final order = buy('TCS', 3, 10005);

      final result = portfolio(cashPaise: 1000000).execute(order);

      expect(result.cashPaise, 1000000 - 30015);
      expect(
        result.holdingOf('TCS'),
        Holding(symbol: 'TCS', quantity: 3, totalInvestedPaise: 30015),
      );
      expect(result.orders, [order]);
    });

    test(
      'is rejected with insufficient cash; exactly all the cash is fine',
      () {
        final result = portfolio(cashPaise: 30015)
            .execute(buy('TCS', 3, 10005));
        expect(result.cashPaise, 0);

        final before = portfolio(cashPaise: 30014);
        expect(
          () => before.execute(buy('TCS', 3, 10005)),
          tradeException('Insufficient funds'),
        );
        expect(before, portfolio(cashPaise: 30014)); // nothing changed
      },
    );
  });

  group('sell', () {
    final tcs = Holding(symbol: 'TCS', quantity: 4, totalInvestedPaise: 40005);
    final infy = Holding(symbol: 'INFY', quantity: 2, totalInvestedPaise: 300);

    test('a partial sell credits the exact value and keeps the proportional '
        'cost basis', () {
      final order = sell('TCS', 1, 11000);

      final result = portfolio(
        cashPaise: 500,
        holdings: [tcs, infy],
      ).execute(order);

      expect(result.cashPaise, 500 + 11000);
      final remaining = result.holdingOf('TCS')!;
      expect(remaining.quantity, 3);
      expect(remaining.totalInvestedPaise, 30004); // 30003.75 → 30004
      expect(remaining.averagePricePaise, 10001); // average preserved
      expect(result.orders, [order]);
    });

    test('a full sell removes the holding and keeps the others in order', () {
      final result = portfolio(holdings: [tcs, infy])
          .execute(sell('TCS', 4, 9000));

      expect(result.holdingOf('TCS'), isNull);
      expect(result.quantityOf('TCS'), 0);
      expect(result.holdings, [infy]);
    });

    test('is rejected with insufficient shares', () {
      final before = portfolio(holdings: [tcs]);

      expect(
        () => before.execute(sell('TCS', 5, 10000)),
        tradeException('You own only 4 TCS shares'),
      );
      expect(
        () => before.execute(sell('INFY', 1, 10000)),
        tradeException('You do not own any INFY shares'),
      );
      expect(before, portfolio(holdings: [tcs])); // nothing changed
    });
  });

  test('executed orders are recorded newest first', () {
    final first = buy('TCS', 2, 10000);
    final second = buy('INFY', 1, 15000);
    final third = sell('TCS', 1, 10500);

    final result = portfolio().execute(first).execute(second).execute(third);

    expect(result.orders, [third, second, first]);
  });
}
