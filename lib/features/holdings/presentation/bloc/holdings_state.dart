import 'package:equatable/equatable.dart';

import '../../../portfolio/domain/entities/holding.dart';
import '../../../portfolio/domain/usecases/sort_holdings_usecase.dart';

enum HoldingsStatus { initial, loading, success, failure }

/// Holds only the holdings and their order, never live prices: each row on
/// the page listens to its own stock's price.
final class HoldingsState extends Equatable {
  const HoldingsState({
    this.status = HoldingsStatus.initial,
    this.holdings = const [],
    this.sort = HoldingsSort.currentValue,
    this.errorMessage,
  });

  final HoldingsStatus status;

  /// Sorted by [sort], at the prices when they were last sorted.
  final List<Holding> holdings;

  final HoldingsSort sort;

  final String? errorMessage;

  HoldingsState copyWith({
    HoldingsStatus? status,
    List<Holding>? holdings,
    HoldingsSort? sort,
    String? errorMessage,
  }) {
    return HoldingsState(
      status: status ?? this.status,
      holdings: holdings ?? this.holdings,
      sort: sort ?? this.sort,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, holdings, sort, errorMessage];
}
