import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/features/portfolio/domain/entities/holding.dart';

void main() {
  Holding holding(int quantity, int totalInvestedPaise) => Holding(
    symbol: 'TCS',
    quantity: quantity,
    totalInvestedPaise: totalInvestedPaise,
  );

  test('the constructor rejects an empty symbol, quantity below 1 and '
      'negative cost', () {
    expect(
      () => Holding(symbol: '', quantity: 1, totalInvestedPaise: 100),
      throwsArgumentError,
    );
    expect(() => holding(0, 100), throwsArgumentError);
    expect(() => holding(1, -1), throwsArgumentError);
  });

  test('current value, profit/loss and its percentage at a live price', () {
    final tcs = holding(4, 40005); // 4 shares that cost ₹400.05 in total

    // Up to ₹110.00: worth 44000, profit 3995 = 9.986…% → 998 bp.
    expect(tcs.currentValuePaise(11000), 44000);
    expect(tcs.profitLossPaise(11000), 3995);
    expect(tcs.profitLossBasisPoints(11000), 998);

    // Down to ₹90.00: worth 36000, loss 4005 = -10.011…% → -1001 bp.
    expect(tcs.currentValuePaise(9000), 36000);
    expect(tcs.profitLossPaise(9000), -4005);
    expect(tcs.profitLossBasisPoints(9000), -1001);
  });

  test('multiple buys add the exact cost', () {
    // 3 @ ₹100.00 then 1 @ ₹100.05
    final result = holding(3, 30000).buy(1, 10005);

    expect(result.quantity, 4);
    expect(result.totalInvestedPaise, 40005);
  });

  test('the average price is rounded half-up to the nearest paise', () {
    expect(holding(3, 30010).averagePricePaise, 10003); // 10003.33 → down
    expect(holding(3, 30020).averagePricePaise, 10007); // 10006.67 → up
    expect(holding(2, 20005).averagePricePaise, 10003); // 10002.5 → up
  });

  test('a partial sell keeps the rounded proportional cost', () {
    // 40005 × 3 / 4 = 30003.75 → 30004 kept, 10001 removed.
    final result = holding(4, 40005).sell(1)!;

    expect(result.quantity, 3);
    expect(result.totalInvestedPaise, 30004);
    expect(result.averagePricePaise, 10001);
  });

  test('selling every share returns null (the holding is removed)', () {
    expect(holding(4, 40005).sell(4), isNull);
  });

  test('rejects an invalid buy or sell', () {
    expect(() => holding(1, 100).buy(0, 100), throwsArgumentError);
    expect(() => holding(1, 100).buy(1, 0), throwsArgumentError);
    expect(() => holding(4, 40000).sell(0), throwsArgumentError);
    expect(() => holding(4, 40000).sell(5), throwsArgumentError);
  });
}
