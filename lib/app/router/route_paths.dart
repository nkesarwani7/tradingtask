abstract final class RoutePaths {
  static const String market = '/market';
  static const String watchlist = '/watchlist';
  static const String holdings = '/holdings';
  static const String orders = '/orders';
  static const String stockDetail = '/stock/:symbol';

  /// Relative to [watchlist]: the full path is /watchlist/add-stock/:watchlistId.
  static const String addStock = 'add-stock/:watchlistId';
}
