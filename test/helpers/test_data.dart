import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/market/domain/entities/stock.dart';

const threeStocks = [
  Stock(symbol: 'AAA', name: 'Stock A', previousClosePaise: 10000),
  Stock(symbol: 'BBB', name: 'Stock B', previousClosePaise: 20000),
  Stock(symbol: 'CCC', name: 'Stock C', previousClosePaise: 30000),
];

/// The feed calls `nextInt(5)` once per slot and subtracts 2, so:
const alwaysUp = 4; // +2 steps (+₹0.10)
const alwaysUnchanged = 2; // 0 steps
const alwaysDown = 0; // -2 steps (-₹0.10)

/// A Random that always returns the same value and counts its calls.
/// Because the feed asks once per slot, [calls] equals the slots run.
class FixedRandom implements Random {
  FixedRandom(this.value);

  final int value;
  int calls = 0;

  @override
  int nextInt(int max) {
    calls++;
    return value;
  }

  @override
  double nextDouble() => throw UnimplementedError();

  @override
  bool nextBool() => throw UnimplementedError();
}

/// Advances fake time by exactly [slots] timer periods.
Future<void> runSlots(
  WidgetTester tester,
  MarketRepositoryImpl feed,
  int slots,
) {
  final slotMicroseconds = 1000000 ~/ feed.slotsPerSecond;
  return tester.pump(Duration(microseconds: slotMicroseconds * slots));
}

/// Listens to every stock's stream and collects all events in order.
List<Quote> recordAllQuotes(MarketRepositoryImpl feed) {
  final events = <Quote>[];
  for (final stock in feed.stocks) {
    feed.watchQuote(stock.symbol).listen(events.add);
  }
  return events;
}

int countFor(List<Quote> events, String symbol) =>
    events.where((quote) => quote.symbol == symbol).length;

/// Keeps the event loop busy so no timer can fire.
void blockEventLoop(Duration duration) {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsed < duration) {}
}
