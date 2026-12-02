import '../entities/order.dart';
import '../exceptions/portfolio_storage_exception.dart';
import '../repositories/portfolio_repository.dart';

/// The order history, newest first: emitted immediately, then again after
/// every new order. Used by the Orders screen, which needs only the orders,
/// not the whole portfolio.
class WatchOrdersUseCase {
  final PortfolioRepository _portfolioRepository;

  WatchOrdersUseCase(this._portfolioRepository);

  /// Emits a [PortfolioStorageException] error if the saved portfolio is
  /// unreadable.
  Stream<List<Order>> call() {
    return _portfolioRepository.watchPortfolio().map(
      (portfolio) => portfolio.orders,
    );
  }
}
