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
