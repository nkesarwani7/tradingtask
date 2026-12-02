abstract final class StorageKeys {
  static const String watchlistsBox = 'watchlists';

  /// The single record in that box: the whole ordered list of watchlists.
  static const String watchlistsKey = 'watchlists';

  static const String portfolioBox = 'portfolio';

  /// The single record in that box: cash, holdings and orders together, so
  /// one write always saves all three.
  static const String portfolioKey = 'portfolio';
}
