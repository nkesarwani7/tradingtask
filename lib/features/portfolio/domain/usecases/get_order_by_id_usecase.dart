import '../entities/order.dart';
import '../exceptions/portfolio_storage_exception.dart';
import '../repositories/portfolio_repository.dart';

/// Finds one executed order, e.g. for the order receipt.
class GetOrderByIdUseCase {
  final PortfolioRepository _portfolioRepository;

  GetOrderByIdUseCase(this._portfolioRepository);

  /// Returns null if there is no order with [orderId].
  /// Throws [PortfolioStorageException] if the saved portfolio is unreadable.
  Order? call({required String orderId}) {
    for (final order in _portfolioRepository.portfolio.orders) {
      if (order.id == orderId) return order;
    }
    return null;
  }
}
