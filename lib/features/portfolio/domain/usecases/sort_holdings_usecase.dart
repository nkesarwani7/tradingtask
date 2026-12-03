import '../../../market/domain/repositories/market_repository.dart';
import '../entities/holding.dart';

/// How the Holdings screen can be sorted. Profit/loss and current value are
/// highest first; symbol is A–Z.
enum HoldingsSort { profitLoss, currentValue, symbol }

/// Sorts holdings by profit/loss or current value at the latest market
/// prices, or by symbol. Holdings with an equal value are ordered by symbol,
/// so the order is always the same.
class SortHoldingsUseCase {
  final MarketRepository _marketRepository;

  SortHoldingsUseCase(this._marketRepository);

  /// Returns a new sorted list; [holdings] itself is not changed.
  List<Holding> call({
    required List<Holding> holdings,
    required HoldingsSort sort,
  }) {
    int valueOf(Holding holding) {
      final pricePaise = _marketRepository.quoteOf(holding.symbol).pricePaise;
      return sort == HoldingsSort.currentValue
          ? holding.currentValuePaise(pricePaise)
          : holding.profitLossPaise(pricePaise);
    }

    final sorted = [...holdings];
    sorted.sort((a, b) {
      if (sort != HoldingsSort.symbol) {
        final byValue = valueOf(b).compareTo(valueOf(a)); // highest first
        if (byValue != 0) return byValue;
      }
      return a.symbol.compareTo(b.symbol);
    });
    return sorted;
  }
}
