import '../entities/portfolio.dart';
import '../exceptions/portfolio_storage_exception.dart';
import '../repositories/portfolio_repository.dart';

/// Reads the current portfolio, e.g. the cash and shares shown on the trade
/// ticket.
class GetPortfolioUseCase {
  final PortfolioRepository _portfolioRepository;

  GetPortfolioUseCase(this._portfolioRepository);

  /// Throws [PortfolioStorageException] if the saved portfolio is unreadable.
  Portfolio call() {
    return _portfolioRepository.portfolio;
  }
}
