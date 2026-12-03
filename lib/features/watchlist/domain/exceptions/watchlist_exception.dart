import '../../../../core/error/app_exception.dart';

/// Thrown when a watchlist rule is broken: an empty name or symbol, an
/// unknown stock, or the id of a watchlist that no longer exists.
class WatchlistException extends AppException {
  const WatchlistException(super.message);
}
