abstract final class RoutePaths {
  static const String market = '/market';
  static const String watchlist = '/watchlist';
  static const String holdings = '/holdings';
  static const String orders = '/orders';
  static const String stockDetail = '/stock/:symbol';

  /// Buy or Sell is passed as a query parameter, e.g. /stock/TCS/trade?side=sell.
  static const String tradeTicket = '/stock/:symbol/trade';
  static const String orderReceipt = '/order/:orderId';

  /// Relative to [watchlist]: the full path is /watchlist/add-stock/:watchlistId.
  static const String addStock = 'add-stock/:watchlistId';
}
