abstract final class StorageKeys {
  /// Hive box that holds the watchlists.
  static const String watchlistsBox = 'watchlists';

  /// The single record in that box: the whole ordered list of watchlists.
  static const String watchlistsKey = 'watchlists';
}
