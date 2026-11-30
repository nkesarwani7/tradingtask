import '../entities/quote.dart';
import '../entities/stock.dart';

/// What the rest of the app needs from the market. Features and widgets
/// depend on this class, not on the mock feed that implements it.
abstract interface class MarketRepository {
  /// All tradable stocks, in display order. Screens read the stock list from
  /// here instead of importing the catalog from the data layer.
  List<Stock> get stocks;

  /// The latest quote. Throws [ArgumentError] for an unknown symbol.
  Quote quoteOf(String symbol);

  /// Emits a new quote each time this one stock's price changes.
  /// Throws [ArgumentError] for an unknown symbol.
  Stream<Quote> watchQuote(String symbol);

  /// Starts price updates. Does nothing if already running.
  void start();

  /// Stops price updates. Quotes keep their last values.
  void pause();

  Future<void> dispose();
}
