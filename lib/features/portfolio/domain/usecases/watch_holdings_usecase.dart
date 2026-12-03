import '../entities/holding.dart';
import '../exceptions/portfolio_storage_exception.dart';
import '../repositories/portfolio_repository.dart';

/// The user's holdings, in the order the stocks were first bought: emitted
/// immediately, then again after every new order. Used by the Holdings
/// screen, which needs only the holdings, not the whole portfolio.
class WatchHoldingsUseCase {
  final PortfolioRepository _portfolioRepository;

  WatchHoldingsUseCase(this._portfolioRepository);

  /// Emits a [PortfolioStorageException] error if the saved portfolio is
  /// unreadable.
  Stream<List<Holding>> call() {
    return _portfolioRepository.watchPortfolio().map(
      (portfolio) => portfolio.holdings,
    );
  }
}
