import '../../../market/domain/repositories/market_repository.dart';
import '../entities/holding.dart';

/// How the Holdings screen can be sorted. Both orders are highest first.
enum HoldingsSort { currentValue, profitLoss }

/// Sorts holdings by current value or profit/loss at the latest market
/// prices. Holdings with an equal value are ordered by symbol, so the order
/// is always the same.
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
      return switch (sort) {
        HoldingsSort.currentValue => holding.currentValuePaise(pricePaise),
        HoldingsSort.profitLoss => holding.profitLossPaise(pricePaise),
      };
    }

    final sorted = [...holdings];
    sorted.sort((a, b) {
      final byValue = valueOf(b).compareTo(valueOf(a)); // highest first
      return byValue != 0 ? byValue : a.symbol.compareTo(b.symbol);
    });
    return sorted;
  }
}
