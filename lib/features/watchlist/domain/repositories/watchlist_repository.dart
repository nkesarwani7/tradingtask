import '../entities/watchlist.dart';
import '../exceptions/watchlist_exception.dart';

/// Stores watchlists. Name and symbol rules belong to the Watchlist entity,
/// and whether a stock exists is checked by AddStockToWatchlistUseCase, so
/// the app reaches create, rename and add-stock through those use cases.
abstract interface class WatchlistRepository {
  /// Emits the current watchlists immediately, then the new list after every
  /// change. Emitted lists are read-only.
  Stream<List<Watchlist>> watchWatchlists();

  /// Creates an empty watchlist at the end and returns it.
  /// Throws [WatchlistException] if the Watchlist entity rejects [name].
  Future<Watchlist> createWatchlist(String name);

  /// Throws [WatchlistException] if the id is unknown or the Watchlist
  /// entity rejects [name].
  Future<void> renameWatchlist(String watchlistId, String name);

  /// Deleting the last watchlist is allowed and leaves no watchlists.
  /// Throws [WatchlistException] if the id is unknown.
  Future<void> deleteWatchlist(String watchlistId);

  /// [symbol] should be a known stock (see AddStockToWatchlistUseCase).
  /// Adding a symbol that is already in the watchlist does nothing.
  /// Throws [WatchlistException] if the id is unknown.
  Future<void> addStock(String watchlistId, String symbol);

  /// Throws [WatchlistException] if the id is unknown.
  Future<void> removeStock(String watchlistId, String symbol);

  /// Moves a stock within one watchlist. [toIndex] is its final position.
  /// Throws [WatchlistException] if the id is unknown.
  Future<void> moveStock(String watchlistId, int fromIndex, int toIndex);

  /// Closes the change stream. Current subscribers receive "done".
  Future<void> dispose();
}
