import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/holdings/presentation/bloc/holdings_bloc.dart';
import 'package:tradingtask/features/holdings/presentation/bloc/holdings_event.dart';
import 'package:tradingtask/features/holdings/presentation/bloc/holdings_state.dart';
import 'package:tradingtask/features/portfolio/domain/entities/holding.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/portfolio_storage_exception.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/sort_holdings_usecase.dart';

import '../../../../helpers/test_data.dart';

// Bloc test: add an event, then check the states the bloc emits. Both use
// cases are mocks: we feed the holdings stream by hand and decide what each
// sort returns.
void main() {
  late MockWatchHoldingsUseCase mockWatchHoldingsUseCase;
  late MockSortHoldingsUseCase mockSortHoldingsUseCase;
  late StreamController<List<Holding>> holdingsController;

  final tcs = Holding(symbol: 'TCS', quantity: 2, totalInvestedPaise: 771150);
  final infy = Holding(symbol: 'INFY', quantity: 5, totalInvestedPaise: 777050);

  const loading = HoldingsState(status: HoldingsStatus.loading);

  setUp(() {
    mockWatchHoldingsUseCase = MockWatchHoldingsUseCase();
    mockSortHoldingsUseCase = MockSortHoldingsUseCase();
    // Single-subscription: events added before the bloc listens are kept.
    holdingsController = StreamController<List<Holding>>();
    when(() => mockWatchHoldingsUseCase.call())
        .thenAnswer((_) => holdingsController.stream);
  });

  tearDown(() {
    // Not awaited: an un-listened controller's close() never completes.
    holdingsController.close();
  });

  HoldingsBloc buildBloc() =>
      HoldingsBloc(mockWatchHoldingsUseCase, mockSortHoldingsUseCase);

  blocTest<HoldingsBloc, HoldingsState>(
    'emits loading, then the holdings sorted by current value',
    setUp: () {
      when(
        () => mockSortHoldingsUseCase.call(
          holdings: [tcs, infy],
          sort: HoldingsSort.currentValue,
        ),
      ).thenReturn([infy, tcs]);
    },
    build: buildBloc,
    act: (bloc) {
      bloc.add(const HoldingsSubscriptionRequested());
      holdingsController.add([tcs, infy]);
    },
    expect: () => [
      loading,
      HoldingsState(status: HoldingsStatus.success, holdings: [infy, tcs]),
    ],
  );

  blocTest<HoldingsBloc, HoldingsState>(
    'changing the sort re-sorts the current holdings',
    setUp: () {
      when(
        () => mockSortHoldingsUseCase.call(
          holdings: [infy, tcs],
          sort: HoldingsSort.profitLoss,
        ),
      ).thenReturn([tcs, infy]);
    },
    build: buildBloc,
    seed: () =>
        HoldingsState(status: HoldingsStatus.success, holdings: [infy, tcs]),
    act: (bloc) => bloc.add(const HoldingsSortChanged(HoldingsSort.profitLoss)),
    expect: () => [
      HoldingsState(
        status: HoldingsStatus.success,
        holdings: [tcs, infy],
        sort: HoldingsSort.profitLoss,
      ),
    ],
  );

  blocTest<HoldingsBloc, HoldingsState>(
    'a storage error emits failure with its message',
    build: buildBloc,
    act: (bloc) {
      bloc.add(const HoldingsSubscriptionRequested());
      holdingsController.addError(
        const PortfolioStorageException(
          'Your saved portfolio could not be read.',
        ),
      );
    },
    expect: () => [
      loading,
      const HoldingsState(
        status: HoldingsStatus.failure,
        errorMessage: 'Your saved portfolio could not be read.',
      ),
    ],
  );
}
