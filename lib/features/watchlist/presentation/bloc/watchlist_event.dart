import 'package:equatable/equatable.dart';

sealed class WatchlistEvent extends Equatable {
  const WatchlistEvent();

  @override
  List<Object> get props => [];
}

/// Starts listening to the repository. Added once, when the page opens.
final class WatchlistSubscriptionRequested extends WatchlistEvent {
  const WatchlistSubscriptionRequested();
}

final class WatchlistSelected extends WatchlistEvent {
  const WatchlistSelected(this.watchlistId);

  final String watchlistId;

  @override
  List<Object> get props => [watchlistId];
}

final class WatchlistCreated extends WatchlistEvent {
  const WatchlistCreated(this.name);

  final String name;

  @override
  List<Object> get props => [name];
}

final class WatchlistRenamed extends WatchlistEvent {
  const WatchlistRenamed({required this.watchlistId, required this.name});

  final String watchlistId;
  final String name;

  @override
  List<Object> get props => [watchlistId, name];
}

final class WatchlistDeleted extends WatchlistEvent {
  const WatchlistDeleted(this.watchlistId);

  final String watchlistId;

  @override
  List<Object> get props => [watchlistId];
}

final class WatchlistStockAdded extends WatchlistEvent {
  const WatchlistStockAdded({required this.watchlistId, required this.symbol});

  final String watchlistId;
  final String symbol;

  @override
  List<Object> get props => [watchlistId, symbol];
}

final class WatchlistStockRemoved extends WatchlistEvent {
  const WatchlistStockRemoved({
    required this.watchlistId,
    required this.symbol,
  });

  final String watchlistId;
  final String symbol;

  @override
  List<Object> get props => [watchlistId, symbol];
}

/// Moves a stock within one watchlist. [toIndex] is its final position.
final class WatchlistStockMoved extends WatchlistEvent {
  const WatchlistStockMoved({
    required this.watchlistId,
    required this.fromIndex,
    required this.toIndex,
  });

  final String watchlistId;
  final int fromIndex;
  final int toIndex;

  @override
  List<Object> get props => [watchlistId, fromIndex, toIndex];
}
