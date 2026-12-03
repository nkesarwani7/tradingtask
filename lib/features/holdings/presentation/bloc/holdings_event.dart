import 'package:equatable/equatable.dart';

import '../../../portfolio/domain/usecases/sort_holdings_usecase.dart';

sealed class HoldingsEvent extends Equatable {
  const HoldingsEvent();

  @override
  List<Object> get props => [];
}

/// Starts listening to the holdings. Added once, when the page opens.
final class HoldingsSubscriptionRequested extends HoldingsEvent {
  const HoldingsSubscriptionRequested();
}

/// The user picked a sort order. The holdings are re-sorted at the latest
/// prices.
final class HoldingsSortChanged extends HoldingsEvent {
  const HoldingsSortChanged(this.sort);

  final HoldingsSort sort;

  @override
  List<Object> get props => [sort];
}

/// The price of a held stock changed. Added by HoldingsBloc itself while the
/// sort depends on prices, so the holdings are re-sorted.
final class HoldingsPricesChanged extends HoldingsEvent {
  const HoldingsPricesChanged();
}
