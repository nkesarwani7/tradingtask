import 'package:equatable/equatable.dart';

import '../../domain/entities/watchlist.dart';

enum WatchlistStatus { initial, loading, success, failure }

final class WatchlistState extends Equatable {
  /// [watchlists] is stored as a read-only copy, like Watchlist.symbols, so
  /// nobody can change the state's list from outside.
  WatchlistState({
    this.status = WatchlistStatus.initial,
    List<Watchlist> watchlists = const [],
    this.selectedWatchlistId,
    this.errorMessage,
  }) : watchlists = List.unmodifiable(watchlists);

  final WatchlistStatus status;
  final List<Watchlist> watchlists;

  /// Id of the watchlist on screen. Null until loaded, when there are no
  /// watchlists, or after a load failure.
  final String? selectedWatchlistId;

  /// Message for the last failed action, shown once by the page.
  final String? errorMessage;

  Watchlist? get selectedWatchlist {
    for (final watchlist in watchlists) {
      if (watchlist.id == selectedWatchlistId) return watchlist;
    }
    return null;
  }

  WatchlistState copyWith({
    WatchlistStatus? status,
    List<Watchlist>? watchlists,
    String? selectedWatchlistId,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return WatchlistState(
      status: status ?? this.status,
      watchlists: watchlists ?? this.watchlists,
      selectedWatchlistId: selectedWatchlistId ?? this.selectedWatchlistId,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    watchlists,
    selectedWatchlistId,
    errorMessage,
  ];
}
