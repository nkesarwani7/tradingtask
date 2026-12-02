/// Thrown when a watchlist rule is broken: an empty name or symbol, an
/// unknown stock, or the id of a watchlist that no longer exists.
class WatchlistException implements Exception {
  const WatchlistException(this.message);

  final String message;

  @override
  String toString() => message;
}
