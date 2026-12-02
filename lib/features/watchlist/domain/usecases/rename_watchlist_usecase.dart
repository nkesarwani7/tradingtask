import '../entities/watchlist.dart';
import '../repositories/watchlist_repository.dart';

/// Renames a watchlist.
///
/// The new name is checked with the Watchlist naming rule first, so an empty
/// name is rejected before the repository is called.
class RenameWatchlistUseCase {
  final WatchlistRepository _watchlistRepository;

  RenameWatchlistUseCase(this._watchlistRepository);

  /// Throws WatchlistException for an empty name or an unknown watchlist.
  Future<void> call({required String watchlistId, required String name}) async {
    final validName = Watchlist.normalizeName(name);
    await _watchlistRepository.renameWatchlist(watchlistId, validName);
  }
}
