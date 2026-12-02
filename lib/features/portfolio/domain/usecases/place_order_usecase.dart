import '../../../market/domain/repositories/market_repository.dart';
import '../entities/order.dart';
import '../exceptions/portfolio_storage_exception.dart';
import '../exceptions/trade_exception.dart';
import '../repositories/portfolio_repository.dart';

/// Places a market order at the latest price, read at submit time, and saves
/// the result. The trading rules live in the Portfolio entity. Only one order
/// is placed at a time; the app shares one instance, so this covers every
/// ticket.
class PlaceOrderUseCase {
  final PortfolioRepository _portfolioRepository;
  final MarketRepository _marketRepository;
  final DateTime Function() _now;

  /// [now] is the clock used for the order time; tests pass a fixed one.
  PlaceOrderUseCase(
    this._portfolioRepository,
    this._marketRepository, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  bool _isPlacingOrder = false;

  /// Returns the executed order.
  ///
  /// Throws [TradeException] for an unknown stock, a quantity below 1, not
  /// enough cash, not enough shares, or while another order is being placed.
  /// Throws [PortfolioStorageException] if the portfolio cannot be read or
  /// saved. Nothing is saved when anything is thrown.
  Future<Order> call({
    required String symbol,
    required OrderSide side,
    required int quantity,
  }) async {
    // Checked and set before the first await, so a second call that arrives
    // while this one is saving is rejected.
    if (_isPlacingOrder) {
      throw const TradeException('Another order is being placed');
    }
    _isPlacingOrder = true;
    try {
      if (!_marketRepository.stocks.any((stock) => stock.symbol == symbol)) {
        throw TradeException('Unknown stock: $symbol');
      }

      // Read the latest portfolio and price now, at the moment of the order.
      final portfolio = _portfolioRepository.portfolio;
      final pricePaise = _marketRepository.quoteOf(symbol).pricePaise;

      final executedAt = _now();
      final order = Order(
        id: _newOrderId(executedAt, portfolio.orders),
        symbol: symbol,
        side: side,
        quantity: quantity,
        pricePaise: pricePaise,
        executedAt: executedAt,
      );

      await _portfolioRepository.savePortfolio(portfolio.execute(order));
      return order;
    } finally {
      _isPlacingOrder = false;
    }
  }

  /// A timestamp id, increased by one if it is already taken.
  String _newOrderId(DateTime executedAt, List<Order> existingOrders) {
    var id = executedAt.microsecondsSinceEpoch;
    while (existingOrders.any((order) => order.id == '$id')) {
      id++;
    }
    return '$id';
  }
}
