import 'dart:async';
import 'dart:math';

import '../../domain/repositories/market_repository.dart';
import '../../domain/entities/quote.dart';
import '../../domain/entities/stock.dart';
import '../datasources/stock_catalog.dart';

/// Mock live market feed. The app creates exactly one and shares it.
///
/// One periodic timer updates one stock per tick, going through the stocks
/// in order. Each update moves the price by a few ₹0.05 steps; if the price
/// ends up unchanged, no event is sent.
class MarketRepositoryImpl implements MarketRepository {
  MarketRepositoryImpl({this.stocks = stockCatalog, Random? random})
    : _random = random ?? Random() {
    for (final stock in stocks) {
      _quotes[stock.symbol] = Quote(
        symbol: stock.symbol,
        pricePaise: stock.previousClosePaise,
        previousClosePaise: stock.previousClosePaise,
      );
      _controllers[stock.symbol] = StreamController<Quote>.broadcast();
    }
  }

  /// Time between two updates. With 10 stocks, each stock is updated
  /// 5 times per second.
  static const updateInterval = Duration(milliseconds: 20);
  static const tickSizePaise = 5;

  @override
  final List<Stock> stocks;
  final Random _random;

  final Map<String, Quote> _quotes = {};
  final Map<String, StreamController<Quote>> _controllers = {};

  Timer? _timer;

  /// Index in [stocks] of the stock the next tick updates.
  int _nextStockIndex = 0;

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
    if (isRunning) return;
    _timer = Timer.periodic(updateInterval, (_) => _updateNextStock());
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

  void _updateNextStock() {
    final symbol = stocks[_nextStockIndex].symbol;
    _nextStockIndex = (_nextStockIndex + 1) % stocks.length;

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
}
