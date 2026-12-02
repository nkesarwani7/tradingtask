import '../entities/watchlist.dart';
import '../repositories/watchlist_repository.dart';

/// Creates a new, empty watchlist.
///
/// The name is checked with the Watchlist naming rule first, so an empty
/// name is rejected before the repository is called.
class CreateWatchlistUseCase {
  final WatchlistRepository _watchlistRepository;

  CreateWatchlistUseCase(this._watchlistRepository);

  /// Returns the created watchlist. Throws WatchlistException for an empty
  /// name.
  Future<Watchlist> call({required String name}) async {
    final validName = Watchlist.normalizeName(name);
    return _watchlistRepository.createWatchlist(validName);
  }
}
