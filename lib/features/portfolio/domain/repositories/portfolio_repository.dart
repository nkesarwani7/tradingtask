import '../entities/portfolio.dart';
import '../exceptions/portfolio_storage_exception.dart';

/// Stores the user's portfolio: cash, holdings and order history, always
/// together. Trading rules belong to the Portfolio entity; this repository
/// only keeps the latest portfolio and saves it.
///
/// If the saved portfolio cannot be read, the repository stays in an error
/// state: [portfolio] and [watchPortfolio] report a
/// [PortfolioStorageException], and [savePortfolio] refuses to write, so the
/// saved data is never replaced.
abstract interface class PortfolioRepository {
  /// Throws [PortfolioStorageException] if the saved portfolio is unreadable.
  Portfolio get portfolio;

  /// Emits the current portfolio immediately, then the new portfolio after
  /// every successful save. If the saved portfolio is unreadable, emits a
  /// [PortfolioStorageException] error instead and closes.
  Stream<Portfolio> watchPortfolio();

  /// Saves [portfolio] as the new current portfolio. Saves happen one after
  /// another in the order they were called.
  ///
  /// Throws [PortfolioStorageException] if the saved portfolio was unreadable
  /// (nothing is written) or if saving fails (nothing changes).
  Future<void> savePortfolio(Portfolio portfolio);

  /// Closes the change stream. Current subscribers receive "done".
  Future<void> dispose();
}
