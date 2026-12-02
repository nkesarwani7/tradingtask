import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/data/datasources/stock_catalog.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';

import '../../../../helpers/test_data.dart';

// Tests that need the timer use `testWidgets`, which runs on fake time, so
// the number of slots is exact. Each one pauses the feed at the end because
// testWidgets fails if a timer is still running.

void main() {
  group('quotes', () {
    test('start at the previous close', () {
      final feed = MarketRepositoryImpl(stocks: threeStocks);
      final quote = feed.quoteOf('BBB');
      expect(quote.pricePaise, 20000);
      expect(quote.previousClosePaise, 20000);
      expect(quote.changePaise, 0);
    });

    test('change and percentage are calculated from the previous close', () {
      const quote = Quote(
        symbol: 'X',
        pricePaise: 10125,
        previousClosePaise: 10000,
      );
      expect(quote.changePaise, 125);
      expect(quote.changeBasisPoints, 125); // 1.25 %
    });
  });

  group('round-robin schedule', () {
    testWidgets('10 stocks: 50 slots per second, 5 per stock', (tester) async {
      final feed = MarketRepositoryImpl(random: FixedRandom(alwaysUp))..start();
      final events = recordAllQuotes(feed);
      expect(feed.slotsPerSecond, 50);

      await tester.pump(const Duration(seconds: 1));

      expect(events, hasLength(50));
      for (final stock in stockCatalog) {
        expect(countFor(events, stock.symbol), 5);
      }
      feed.pause();
    });
  });

  group('price updates', () {
    testWidgets('only the updated stock\'s stream receives an event', (
      tester,
    ) async {
      final feed = MarketRepositoryImpl(
        stocks: threeStocks,
        random: FixedRandom(alwaysUp),
      )..start();
      final aaaEvents = <Quote>[];
      final bbbEvents = <Quote>[];
      feed.watchQuote('AAA').listen(aaaEvents.add);
      feed.watchQuote('BBB').listen(bbbEvents.add);

      await runSlots(tester, feed, 1); // the first slot belongs to AAA

      expect(aaaEvents.single.pricePaise, 10010); // +2 steps of 5 paise
      expect(bbbEvents, isEmpty);
      expect(feed.quoteOf('AAA').pricePaise, 10010);
      feed.pause();
    });

    testWidgets('prices move in small ₹0.05 steps and stay positive', (
      tester,
    ) async {
      final feed = MarketRepositoryImpl(random: Random(1))..start();
      final events = recordAllQuotes(feed);

      await tester.pump(const Duration(seconds: 100)); // 5,000 slots
      feed.pause();

      expect(events.length, greaterThan(3000)); // about 4 in 5 slots change
      final lastPrice = {
        for (final stock in stockCatalog)
          stock.symbol: stock.previousClosePaise,
      };
      for (final quote in events) {
        final move = quote.pricePaise - lastPrice[quote.symbol]!;
        expect(quote.pricePaise % MarketRepositoryImpl.tickSizePaise, 0);
        expect(quote.pricePaise, greaterThan(0));
        expect(move.abs(), inInclusiveRange(5, 10)); // 1 or 2 steps
        lastPrice[quote.symbol] = quote.pricePaise;
      }
    });
  });

  group('start, pause and dispose', () {
    testWidgets('pause stops updates; start continues without a burst', (
      tester,
    ) async {
      final feed = MarketRepositoryImpl(
        stocks: threeStocks,
        random: FixedRandom(alwaysUp),
      )..start();
      final events = recordAllQuotes(feed);

      await tester.pump(const Duration(seconds: 1));
      expect(events, hasLength(15));

      feed.pause();
      expect(feed.isRunning, isFalse);
      await tester.pump(const Duration(seconds: 5));
      expect(events, hasLength(15)); // nothing while paused

      feed.start();
      await runSlots(tester, feed, 1);
      expect(events, hasLength(16)); // one slot, not 5 seconds of catch-up
      feed.pause();
    });

    test('dispose stops the timer and closes the streams', () async {
      final feed = MarketRepositoryImpl(stocks: threeStocks)..start();
      var streamClosed = false;
      feed.watchQuote('AAA').listen(null, onDone: () => streamClosed = true);

      await feed.dispose();

      expect(feed.isRunning, isFalse);
      expect(streamClosed, isTrue);
    });
  });
}
