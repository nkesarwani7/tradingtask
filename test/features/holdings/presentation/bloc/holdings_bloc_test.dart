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

// Bloc test: add an event, then check the states the bloc emits. All use
// cases are mocks: we feed the holdings and price-change streams by hand and
// decide what each sort returns.
void main() {
  late MockWatchHoldingsUseCase mockWatchHoldingsUseCase;
  late MockSortHoldingsUseCase mockSortHoldingsUseCase;
  late MockWatchPriceChangesUseCase mockWatchPriceChangesUseCase;
  late StreamController<List<Holding>> holdingsController;
  late StreamController<void> pricesController;

  final tcs = Holding(symbol: 'TCS', quantity: 2, totalInvestedPaise: 771150);
  final infy = Holding(symbol: 'INFY', quantity: 5, totalInvestedPaise: 777050);

  const loading = HoldingsState(status: HoldingsStatus.loading);

  // Used by the price-change test as the sort's result.
  var currentOrder = <Holding>[];

  // Lets tests match any list of holdings with any(named: 'holdings').
  setUpAll(() => registerFallbackValue(<Holding>[]));

  setUp(() {
    mockWatchHoldingsUseCase = MockWatchHoldingsUseCase();
    mockSortHoldingsUseCase = MockSortHoldingsUseCase();
    mockWatchPriceChangesUseCase = MockWatchPriceChangesUseCase();
    // Single-subscription: events added before the bloc listens are kept.
    holdingsController = StreamController<List<Holding>>();
    pricesController = StreamController<void>.broadcast();
    when(() => mockWatchHoldingsUseCase.call())
        .thenAnswer((_) => holdingsController.stream);
    when(() => mockWatchPriceChangesUseCase.call(['TCS', 'INFY']))
        .thenAnswer((_) => pricesController.stream);
    when(() => mockWatchPriceChangesUseCase.call(['INFY', 'TCS']))
        .thenAnswer((_) => pricesController.stream);
  });

  tearDown(() {
    // Not awaited: an un-listened controller's close() never completes.
    holdingsController.close();
    pricesController.close();
  });

  HoldingsBloc buildBloc() => HoldingsBloc(
    mockWatchHoldingsUseCase,
    mockSortHoldingsUseCase,
    mockWatchPriceChangesUseCase,
  );

  blocTest<HoldingsBloc, HoldingsState>(
    'emits loading, then the holdings sorted by profit/loss',
    setUp: () {
      when(
        () => mockSortHoldingsUseCase.call(
          holdings: [tcs, infy],
          sort: HoldingsSort.profitLoss,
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
    'a price change re-sorts; an unchanged order emits nothing',
    setUp: () {
      // The sort returns whatever order the current "prices" give.
      currentOrder = [infy, tcs];
      when(
        () => mockSortHoldingsUseCase.call(
          holdings: any(named: 'holdings'),
          sort: HoldingsSort.profitLoss,
        ),
      ).thenAnswer((_) => currentOrder);
    },
    build: buildBloc,
    act: (bloc) async {
      bloc.add(const HoldingsSubscriptionRequested());
      holdingsController.add([tcs, infy]);
      await pumpEventQueue();
      currentOrder = [tcs, infy]; // prices moved: TCS is now first
      pricesController.add(null);
      await pumpEventQueue();
      pricesController.add(null); // order unchanged
    },
    expect: () => [
      loading,
      HoldingsState(status: HoldingsStatus.success, holdings: [infy, tcs]),
      HoldingsState(status: HoldingsStatus.success, holdings: [tcs, infy]),
    ],
    verify: (_) {
      // Subscribed once for the holdings, not again on each price change.
      verify(() => mockWatchPriceChangesUseCase.call(['INFY', 'TCS']))
          .called(1);
    },
  );

  blocTest<HoldingsBloc, HoldingsState>(
    'changing to current value re-sorts and keeps listening to prices',
    setUp: () {
      when(
        () => mockSortHoldingsUseCase.call(
          holdings: [infy, tcs],
          sort: HoldingsSort.currentValue,
        ),
      ).thenReturn([tcs, infy]);
    },
    build: buildBloc,
    seed: () =>
        HoldingsState(status: HoldingsStatus.success, holdings: [infy, tcs]),
    act: (bloc) async {
      bloc.add(const HoldingsSortChanged(HoldingsSort.currentValue));
      await pumpEventQueue();
      expect(pricesController.hasListener, isTrue);
    },
    expect: () => [
      HoldingsState(
        status: HoldingsStatus.success,
        holdings: [tcs, infy],
        sort: HoldingsSort.currentValue,
      ),
    ],
    verify: (_) {
      verify(() => mockWatchPriceChangesUseCase.call(['TCS', 'INFY']))
          .called(1);
    },
  );

  blocTest<HoldingsBloc, HoldingsState>(
    'sorting by symbol stops listening to prices',
    setUp: () {
      when(
        () => mockSortHoldingsUseCase.call(
          holdings: any(named: 'holdings'),
          sort: HoldingsSort.currentValue,
        ),
      ).thenReturn([infy, tcs]);
      when(
        () => mockSortHoldingsUseCase.call(
          holdings: any(named: 'holdings'),
          sort: HoldingsSort.symbol,
        ),
      ).thenReturn([infy, tcs]);
    },
    build: buildBloc,
    seed: () =>
        HoldingsState(status: HoldingsStatus.success, holdings: [infy, tcs]),
    act: (bloc) async {
      bloc.add(const HoldingsSortChanged(HoldingsSort.currentValue));
      await pumpEventQueue();
      expect(pricesController.hasListener, isTrue);
      bloc.add(const HoldingsSortChanged(HoldingsSort.symbol));
      await pumpEventQueue();
      expect(pricesController.hasListener, isFalse);
    },
    expect: () => [
      HoldingsState(
        status: HoldingsStatus.success,
        holdings: [infy, tcs],
        sort: HoldingsSort.currentValue,
      ),
      HoldingsState(
        status: HoldingsStatus.success,
        holdings: [infy, tcs],
        sort: HoldingsSort.symbol,
      ),
    ],
  );

  test('closing the bloc stops listening to prices', () async {
    when(
      () => mockSortHoldingsUseCase.call(
        holdings: any(named: 'holdings'),
        sort: HoldingsSort.profitLoss,
      ),
    ).thenReturn([infy, tcs]);
    final bloc = buildBloc()..add(const HoldingsSubscriptionRequested());
    holdingsController.add([tcs, infy]);
    await pumpEventQueue();
    expect(pricesController.hasListener, isTrue);

    await bloc.close();

    expect(pricesController.hasListener, isFalse);
  });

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
