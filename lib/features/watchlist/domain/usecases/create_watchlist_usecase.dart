import '../entities/watchlist.dart';
import '../repositories/watchlist_repository.dart';

/// Creates a new, empty watchlist. An empty name is rejected before the
/// repository is called.
class CreateWatchlistUseCase {
  final WatchlistRepository _watchlistRepository;

  CreateWatchlistUseCase(this._watchlistRepository);

  /// Returns the created watchlist.
  Future<Watchlist> call({required String name}) async {
    final validName = Watchlist.normalizeName(name);
    return _watchlistRepository.createWatchlist(validName);
  }
}
