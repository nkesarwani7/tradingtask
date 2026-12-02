import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/watchlist.dart';
import '../../domain/exceptions/watchlist_exception.dart';
import '../../domain/repositories/watchlist_repository.dart';
import '../../domain/usecases/add_stock_to_watchlist_usecase.dart';
import '../../domain/usecases/create_watchlist_usecase.dart';
import '../../domain/usecases/rename_watchlist_usecase.dart';
import 'watchlist_event.dart';
import 'watchlist_state.dart';

/// Keeps track of the watchlists and which one is selected.
///
/// The list itself only ever comes from the repository's stream, so the state
/// always mirrors what the repository holds. Actions never change the list
/// directly; their result arrives through that same stream.
///
/// Create, rename and add-stock have domain rules, so they go through use
/// cases. Subscribe, delete, remove-stock and reorder are plain repository
/// calls. If an action fails, the list is untouched and only errorMessage is
/// set.
class WatchlistBloc extends Bloc<WatchlistEvent, WatchlistState> {
  final WatchlistRepository _watchlistRepository;
  final CreateWatchlistUseCase _createWatchlistUseCase;
  final RenameWatchlistUseCase _renameWatchlistUseCase;
  final AddStockToWatchlistUseCase _addStockToWatchlistUseCase;

  WatchlistBloc(
    this._watchlistRepository,
    this._createWatchlistUseCase,
    this._renameWatchlistUseCase,
    this._addStockToWatchlistUseCase,
  ) : super(WatchlistState()) {
    on<WatchlistSubscriptionRequested>(_onSubscriptionRequested);
    on<WatchlistSelected>(_onSelected);
    on<WatchlistCreated>(_onCreated);
    on<WatchlistRenamed>(_onRenamed);
    on<WatchlistDeleted>(_onDeleted);
    on<WatchlistStockAdded>(_onStockAdded);
    on<WatchlistStockRemoved>(_onStockRemoved);
    on<WatchlistStockMoved>(_onStockMoved);
  }

  Future<void> _onSubscriptionRequested(
    WatchlistSubscriptionRequested event,
    Emitter<WatchlistState> emit,
  ) async {
    // Subscribe only once, even if the event is added again.
    if (state.status != WatchlistStatus.initial) return;

    emit(state.copyWith(status: WatchlistStatus.loading));

    // emit.forEach listens until the bloc is closed, then cancels the
    // subscription automatically.
    await emit.forEach<List<Watchlist>>(
      _watchlistRepository.watchWatchlists(),
      onData: (watchlists) => WatchlistState(
        status: WatchlistStatus.success,
        watchlists: watchlists,
        selectedWatchlistId: _selectionFor(watchlists),
        errorMessage: state.errorMessage,
      ),
      onError: (error, stackTrace) => state.copyWith(
        status: WatchlistStatus.failure,
        errorMessage: 'Could not load watchlists',
      ),
    );
  }

  void _onSelected(WatchlistSelected event, Emitter<WatchlistState> emit) {
    final exists = state.watchlists.any((w) => w.id == event.watchlistId);
    if (!exists) return;
    emit(state.copyWith(selectedWatchlistId: event.watchlistId));
  }

  Future<void> _onCreated(
    WatchlistCreated event,
    Emitter<WatchlistState> emit,
  ) async {
    emit(state.copyWith(clearErrorMessage: true));
    try {
      final created = await _createWatchlistUseCase.call(name: event.name);
      emit(state.copyWith(selectedWatchlistId: created.id));
    } catch (error) {
      emit(state.copyWith(errorMessage: _messageFor(error)));
    }
  }

  Future<void> _onRenamed(
    WatchlistRenamed event,
    Emitter<WatchlistState> emit,
  ) {
    return _run(
      emit,
      () => _renameWatchlistUseCase.call(
        watchlistId: event.watchlistId,
        name: event.name,
      ),
    );
  }

  Future<void> _onDeleted(
    WatchlistDeleted event,
    Emitter<WatchlistState> emit,
  ) {
    return _run(
      emit,
      () => _watchlistRepository.deleteWatchlist(event.watchlistId),
    );
  }

  Future<void> _onStockAdded(
    WatchlistStockAdded event,
    Emitter<WatchlistState> emit,
  ) {
    return _run(
      emit,
      () => _addStockToWatchlistUseCase.call(
        watchlistId: event.watchlistId,
        symbol: event.symbol,
      ),
    );
  }

  Future<void> _onStockRemoved(
    WatchlistStockRemoved event,
    Emitter<WatchlistState> emit,
  ) {
    return _run(
      emit,
      () => _watchlistRepository.removeStock(event.watchlistId, event.symbol),
    );
  }

  Future<void> _onStockMoved(
    WatchlistStockMoved event,
    Emitter<WatchlistState> emit,
  ) {
    return _run(
      emit,
      () => _watchlistRepository.moveStock(
        event.watchlistId,
        event.fromIndex,
        event.toIndex,
      ),
    );
  }

  /// Runs one repository action. The previous error is cleared first, so the
  /// same error happening twice is still reported twice.
  Future<void> _run(
    Emitter<WatchlistState> emit,
    Future<void> Function() action,
  ) async {
    emit(state.copyWith(clearErrorMessage: true));
    try {
      await action();
    } catch (error) {
      emit(state.copyWith(errorMessage: _messageFor(error)));
    }
  }

  /// Keeps the current selection if that watchlist still exists. Otherwise
  /// selects the first watchlist, or nothing when there are none.
  String? _selectionFor(List<Watchlist> watchlists) {
    final selectedId = state.selectedWatchlistId;
    if (watchlists.any((watchlist) => watchlist.id == selectedId)) {
      return selectedId;
    }
    return watchlists.isEmpty ? null : watchlists.first.id;
  }

  String _messageFor(Object error) {
    if (error is WatchlistException) return error.message;
    return 'Something went wrong. Please try again.';
  }
}
