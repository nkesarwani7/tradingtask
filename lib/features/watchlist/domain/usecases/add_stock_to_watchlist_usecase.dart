import '../../../market/domain/entities/stock.dart';
import '../../../market/domain/repositories/market_repository.dart';
import '../entities/watchlist.dart';
import '../exceptions/watchlist_exception.dart';
import '../repositories/watchlist_repository.dart';

/// Adds a stock to a watchlist, but only a stock that exists in the market.
///
/// This rule needs two repositories (watchlist and market), which is why it
/// lives in a use case instead of the Watchlist entity or a repository.
/// Duplicate prevention and ordering stay in the Watchlist entity.
class AddStockToWatchlistUseCase {
  final WatchlistRepository _watchlistRepository;
  final MarketRepository _marketRepository;

  AddStockToWatchlistUseCase(this._watchlistRepository, this._marketRepository);

  /// [symbol] may be in any case and padded with spaces, e.g. " tcs ".
  /// Throws WatchlistException for an empty or unknown symbol; in that case
  /// the watchlist repository is never called.
  Future<void> call({
    required String watchlistId,
    required String symbol,
  }) async {
    final normalizedSymbol = Watchlist.normalizeSymbol(symbol);
    final stock = _findStock(normalizedSymbol);
    if (stock == null) {
      throw WatchlistException('Unknown stock: $normalizedSymbol');
    }
    // Store the market's own symbol, so saved symbols always match it.
    await _watchlistRepository.addStock(watchlistId, stock.symbol);
  }

  Stock? _findStock(String symbol) {
    for (final stock in _marketRepository.stocks) {
      if (stock.symbol == symbol) return stock;
    }
    return null;
  }
}
