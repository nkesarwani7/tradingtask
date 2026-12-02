import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/features/market/data/datasources/stock_catalog.dart';

void main() {
  test('contains exactly the ten required stocks, in order', () {
    expect(stockCatalog.map((stock) => stock.symbol), [
      'RELIANCE',
      'TCS',
      'INFY',
      'HDFCBANK',
      'ICICIBANK',
      'SBIN',
      'ITC',
      'LT',
      'BHARTIARTL',
      'AXISBANK',
    ]);
  });
}
