import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../../portfolio/domain/entities/holding.dart';
import '../../../portfolio/domain/usecases/sort_holdings_usecase.dart';
import '../../../portfolio/domain/usecases/watch_holdings_usecase.dart';
import 'holdings_event.dart';
import 'holdings_state.dart';

/// The holdings for the Holdings tab, in the chosen sort order. They are
/// sorted when they change (e.g. after a trade) and when the user picks a
/// sort, using the prices at that moment, so rows never jump around while
/// prices move.
class HoldingsBloc extends Bloc<HoldingsEvent, HoldingsState> {
  final WatchHoldingsUseCase _watchHoldingsUseCase;
  final SortHoldingsUseCase _sortHoldingsUseCase;

  HoldingsBloc(this._watchHoldingsUseCase, this._sortHoldingsUseCase)
    : super(const HoldingsState()) {
    on<HoldingsSubscriptionRequested>(_onSubscriptionRequested);
    on<HoldingsSortChanged>(_onSortChanged);
  }

  Future<void> _onSubscriptionRequested(
    HoldingsSubscriptionRequested event,
    Emitter<HoldingsState> emit,
  ) async {
    // Subscribe only once, even if the event is added again.
    if (state.status != HoldingsStatus.initial) return;

    emit(state.copyWith(status: HoldingsStatus.loading));

    // emit.forEach listens until the bloc is closed, then cancels the
    // subscription automatically.
    await emit.forEach<List<Holding>>(
      _watchHoldingsUseCase.call(),
      onData: (holdings) => state.copyWith(
        status: HoldingsStatus.success,
        holdings: _sortHoldingsUseCase.call(
          holdings: holdings,
          sort: state.sort,
        ),
      ),
      onError: (error, stackTrace) => state.copyWith(
        status: HoldingsStatus.failure,
        errorMessage: error is AppException
            ? error.message
            : 'Could not load holdings',
      ),
    );
  }

  void _onSortChanged(HoldingsSortChanged event, Emitter<HoldingsState> emit) {
    emit(
      state.copyWith(
        sort: event.sort,
        holdings: _sortHoldingsUseCase.call(
          holdings: state.holdings,
          sort: event.sort,
        ),
      ),
    );
  }
}
