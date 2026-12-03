import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/portfolio/domain/entities/holding.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/sort_holdings_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with a mock: SortHoldingsUseCase reads the latest prices from
// MarketRepository, so we control those prices.
void main() {
  late MockMarketRepository mockMarketRepository;
  late SortHoldingsUseCase sortHoldingsUseCase;

  void stubPrice(String symbol, int pricePaise) {
    when(() => mockMarketRepository.quoteOf(symbol)).thenReturn(
      Quote(symbol: symbol, pricePaise: pricePaise, previousClosePaise: 1),
    );
  }

  // At the stubbed prices:
  //   TCS:  2 × ₹100 = ₹200 value, cost ₹180 → +₹20
  //   INFY: 4 × ₹50  = ₹200 value, cost ₹240 → -₹40
  //   SBIN: 1 × ₹300 = ₹300 value, cost ₹50  → +₹250
  final tcs = Holding(symbol: 'TCS', quantity: 2, totalInvestedPaise: 18000);
  final infy = Holding(symbol: 'INFY', quantity: 4, totalInvestedPaise: 24000);
  final sbin = Holding(symbol: 'SBIN', quantity: 1, totalInvestedPaise: 5000);

  setUp(() {
    mockMarketRepository = MockMarketRepository();
    sortHoldingsUseCase = SortHoldingsUseCase(mockMarketRepository);
    stubPrice('TCS', 10000);
    stubPrice('INFY', 5000);
    stubPrice('SBIN', 30000);
  });

  test('by current value: highest first, equal values by symbol', () {
    final sorted = sortHoldingsUseCase(
      holdings: [tcs, infy, sbin],
      sort: HoldingsSort.currentValue,
    );

    // TCS and INFY are both worth ₹200, so INFY comes before TCS.
    expect(sorted, [sbin, infy, tcs]);
  });

  test('by profit/loss: highest first, losses last', () {
    final sorted = sortHoldingsUseCase(
      holdings: [tcs, infy, sbin],
      sort: HoldingsSort.profitLoss,
    );

    expect(sorted, [sbin, tcs, infy]);
  });

  test('by symbol: A–Z, prices not needed', () {
    final sorted = sortHoldingsUseCase(
      holdings: [tcs, infy, sbin],
      sort: HoldingsSort.symbol,
    );

    expect(sorted, [infy, sbin, tcs]);
    verifyNever(() => mockMarketRepository.quoteOf(any()));
  });
}
