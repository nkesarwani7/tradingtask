import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../../portfolio/domain/entities/holding.dart';
import '../../../portfolio/domain/usecases/sort_holdings_usecase.dart';
import '../../../portfolio/domain/usecases/watch_holdings_usecase.dart';
import '../../../portfolio/domain/usecases/watch_price_changes_usecase.dart';
import 'holdings_event.dart';
import 'holdings_state.dart';

/// The holdings for the Holdings tab, in the chosen sort order.
///
/// They are sorted when they change (e.g. after a trade), when the user
/// picks a sort and, for profit/loss and current value, whenever a held
/// stock's price changes. The state never holds prices: a price change only
/// triggers a re-sort, which reads the latest prices.
class HoldingsBloc extends Bloc<HoldingsEvent, HoldingsState> {
  final WatchHoldingsUseCase _watchHoldingsUseCase;
  final SortHoldingsUseCase _sortHoldingsUseCase;
  final WatchPriceChangesUseCase _watchPriceChangesUseCase;

  /// Price changes of the held stocks. Replaced only when the holdings or
  /// the sort change, never on a price tick.
  StreamSubscription<void>? _priceSubscription;

  HoldingsBloc(
    this._watchHoldingsUseCase,
    this._sortHoldingsUseCase,
    this._watchPriceChangesUseCase,
  ) : super(const HoldingsState()) {
    on<HoldingsSubscriptionRequested>(_onSubscriptionRequested);
    on<HoldingsSortChanged>(_onSortChanged);
    on<HoldingsPricesChanged>(_onPricesChanged);
  }

  Future<void> _onSubscriptionRequested(
    HoldingsSubscriptionRequested event,
    Emitter<HoldingsState> emit,
  ) async {
    // Subscribe only once, even if the event is added again.
    if (state.status != HoldingsStatus.initial) return;

    emit(state.copyWith(status: HoldingsStatus.loading));

    // emit.onEach listens until the bloc is closed, then cancels the
    // subscription automatically.
    await emit.onEach<List<Holding>>(
      _watchHoldingsUseCase.call(),
      onData: (holdings) {
        emit(
          state.copyWith(
            status: HoldingsStatus.success,
            holdings: _sorted(holdings, state.sort),
          ),
        );
        _listenToPrices();
      },
      onError: (error, stackTrace) {
        _priceSubscription?.cancel();
        emit(
          state.copyWith(
            status: HoldingsStatus.failure,
            errorMessage: error is AppException
                ? error.message
                : 'Could not load holdings',
          ),
        );
      },
    );
  }

  void _onSortChanged(HoldingsSortChanged event, Emitter<HoldingsState> emit) {
    emit(
      state.copyWith(
        sort: event.sort,
        holdings: _sorted(state.holdings, event.sort),
      ),
    );
    _listenToPrices();
  }

  /// Re-sorts at the latest prices. If the order did not change, the new
  /// state equals the old one and nothing is emitted.
  void _onPricesChanged(
    HoldingsPricesChanged event,
    Emitter<HoldingsState> emit,
  ) {
    emit(state.copyWith(holdings: _sorted(state.holdings, state.sort)));
  }

  List<Holding> _sorted(List<Holding> holdings, HoldingsSort sort) {
    return _sortHoldingsUseCase.call(holdings: holdings, sort: sort);
  }

  /// Listens to the prices of the current holdings, but only while the sort
  /// depends on prices. Any previous subscription is cancelled first.
  void _listenToPrices() {
    _priceSubscription?.cancel();
    _priceSubscription = null;
    if (state.sort == HoldingsSort.symbol || state.holdings.isEmpty) return;

    final symbols = [for (final holding in state.holdings) holding.symbol];
    _priceSubscription = _watchPriceChangesUseCase
        .call(symbols)
        .listen((_) => add(const HoldingsPricesChanged()));
  }

  @override
  Future<void> close() async {
    await _priceSubscription?.cancel();
    return super.close();
  }
}
