import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/watch_price_changes_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with a mocked market: we push quotes by hand and check that the
// use case signals them, and that it stops listening when cancelled.
void main() {
  late MockMarketRepository mockMarketRepository;
  late Map<String, StreamController<Quote>> quoteControllers;
  late WatchPriceChangesUseCase watchPriceChangesUseCase;

  setUp(() {
    mockMarketRepository = MockMarketRepository();
    quoteControllers = stubLiveQuotes(mockMarketRepository);
    watchPriceChangesUseCase = WatchPriceChangesUseCase(mockMarketRepository);
  });

  tearDown(() async {
    for (final controller in quoteControllers.values) {
      await controller.close();
    }
  });

  test('signals a price change of any given stock, and only those', () async {
    var changes = 0;
    final subscription = watchPriceChangesUseCase(['TCS', 'INFY'])
        .listen((_) => changes++);

    quoteControllers['TCS']!.add(
      const Quote(symbol: 'TCS', pricePaise: 1, previousClosePaise: 1),
    );
    quoteControllers['INFY']!.add(
      const Quote(symbol: 'INFY', pricePaise: 1, previousClosePaise: 1),
    );
    quoteControllers['SBIN']!.add(
      const Quote(symbol: 'SBIN', pricePaise: 1, previousClosePaise: 1),
    );
    await pumpEventQueue();

    expect(changes, 2);
    await subscription.cancel();
  });

  test('cancelling stops listening to every stock', () async {
    final subscription = watchPriceChangesUseCase(['TCS', 'INFY'])
        .listen((_) {});
    expect(quoteControllers['TCS']!.hasListener, isTrue);
    expect(quoteControllers['INFY']!.hasListener, isTrue);

    await subscription.cancel();

    expect(quoteControllers['TCS']!.hasListener, isFalse);
    expect(quoteControllers['INFY']!.hasListener, isFalse);
  });
}
