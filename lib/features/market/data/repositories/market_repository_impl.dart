import 'dart:async';
import 'dart:math';

import '../../domain/repositories/market_repository.dart';
import '../../domain/entities/quote.dart';
import '../../domain/entities/stock.dart';
import '../datasources/stock_catalog.dart';

/// Mock live market feed. The app creates exactly one and shares it.
///
/// Each second is divided into update "slots". By default every stock gets
/// 5 slots per second, so 10 stocks give 50 slots per second. One periodic
/// timer fires once per slot and moves one stock's price by a few ₹0.05
/// steps. If the price ends up unchanged, no event is sent.
class MarketRepositoryImpl implements MarketRepository {
  MarketRepositoryImpl({
    this.stocks = stockCatalog,
    Map<String, int> ticksPerSecond = const {},
    Random? random,
  }) : _random = random ?? Random(),
       _schedule = _buildSchedule(stocks, ticksPerSecond) {
    for (final stock in stocks) {
      _quotes[stock.symbol] = Quote(
        symbol: stock.symbol,
        pricePaise: stock.previousClosePaise,
        previousClosePaise: stock.previousClosePaise,
      );
      _controllers[stock.symbol] = StreamController<Quote>.broadcast();
    }
  }

  static const defaultTicksPerSecond = 5;
  static const tickSizePaise = 5;

  @override
  final List<Stock> stocks;
  final Random _random;

  /// One second of slots. Each entry is the symbol updated in that slot.
  final List<String> _schedule;
  int _scheduleIndex = 0;

  final Map<String, Quote> _quotes = {};
  final Map<String, StreamController<Quote>> _controllers = {};

  Timer? _timer;
  int _lastTimerTick = 0;

  int get slotsPerSecond => _schedule.length;

  bool get isRunning => _timer != null;

  @override
  Quote quoteOf(String symbol) {
    final quote = _quotes[symbol];
    if (quote == null) throw ArgumentError('Unknown symbol: $symbol');
    return quote;
  }

  @override
  Stream<Quote> watchQuote(String symbol) {
    final controller = _controllers[symbol];
    if (controller == null) throw ArgumentError('Unknown symbol: $symbol');
    return controller.stream;
  }

  @override
  void start() {
    if (isRunning || _schedule.isEmpty) return;
    // Every new Timer counts its ticks from 0, so reset our counter too.
    _lastTimerTick = 0;
    final slotDuration = Duration(microseconds: 1000000 ~/ slotsPerSecond);
    _timer = Timer.periodic(slotDuration, _onTimer);
  }

  @override
  void pause() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<void> dispose() async {
    pause();
    for (final controller in _controllers.values) {
      await controller.close();
    }
  }

  /// `timer.tick` counts how many slot durations have passed since the timer
  /// started. It normally grows by 1 per call. If the app was busy and this
  /// call is late, it grows by more, and we run the missed slots now.
  /// At most one second of slots is run, so a long delay never causes a
  /// burst of outdated updates.
  void _onTimer(Timer timer) {
    final missedSlots = timer.tick - _lastTimerTick;
    _lastTimerTick = timer.tick;
    final slotsToRun = min(missedSlots, slotsPerSecond);
    for (var i = 0; i < slotsToRun; i++) {
      _updateNextStock();
    }
  }

  void _updateNextStock() {
    final symbol = _schedule[_scheduleIndex];
    _scheduleIndex = (_scheduleIndex + 1) % _schedule.length;

    final oldQuote = _quotes[symbol]!;
    final newPricePaise = _nextPricePaise(oldQuote.pricePaise);
    if (newPricePaise == oldQuote.pricePaise) return;

    final newQuote = oldQuote.copyWithPrice(newPricePaise);
    _quotes[symbol] = newQuote;
    _controllers[symbol]!.add(newQuote);
  }

  /// Moves the price by -2 to +2 steps of ₹0.05. The result is always a
  /// multiple of 5 paise and never lower than ₹0.05.
  int _nextPricePaise(int currentPaise) {
    final steps = _random.nextInt(5) - 2;
    final newPaise = currentPaise + steps * tickSizePaise;
    return max(newPaise, tickSizePaise);
  }

  /// Builds one second of slots using round-robin.
  /// Round 0 adds every stock that updates at least once per second, round 1
  /// every stock that updates at least twice, and so on. With 10 stocks at
  /// 5 updates per second: 5 rounds × 10 stocks = 50 slots.
  static List<String> _buildSchedule(
    List<Stock> stocks,
    Map<String, int> ticksPerSecond,
  ) {
    int rateOf(Stock stock) =>
        ticksPerSecond[stock.symbol] ?? defaultTicksPerSecond;

    final highestRate = stocks.map(rateOf).fold(0, max);
    final schedule = <String>[];
    for (var round = 0; round < highestRate; round++) {
      for (final stock in stocks) {
        if (rateOf(stock) > round) schedule.add(stock.symbol);
      }
    }
    return schedule;
  }
}
