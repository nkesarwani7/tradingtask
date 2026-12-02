import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/watchlist/domain/entities/watchlist.dart';
import 'package:tradingtask/features/watchlist/domain/exceptions/watchlist_exception.dart';
import 'package:tradingtask/features/watchlist/presentation/bloc/watchlist_bloc.dart';
import 'package:tradingtask/features/watchlist/presentation/bloc/watchlist_event.dart';
import 'package:tradingtask/features/watchlist/presentation/bloc/watchlist_state.dart';

import '../../../../helpers/test_data.dart';

// Bloc test: add events, then check the states the bloc emits. The repository
// is a mock whose stream we feed by hand, playing the part of the real one.
// Create, rename and add-stock go through use cases, which are mocks too.
void main() {
  late MockWatchlistRepository mockWatchlistRepository;
  late MockCreateWatchlistUseCase mockCreateWatchlistUseCase;
  late MockRenameWatchlistUseCase mockRenameWatchlistUseCase;
  late MockAddStockToWatchlistUseCase mockAddStockToWatchlistUseCase;
  late StreamController<List<Watchlist>> watchlistsController;

  final energy = Watchlist(id: 'energy', name: 'Energy', symbols: const []);

  setUp(() {
    mockWatchlistRepository = MockWatchlistRepository();
    mockCreateWatchlistUseCase = MockCreateWatchlistUseCase();
    mockRenameWatchlistUseCase = MockRenameWatchlistUseCase();
    mockAddStockToWatchlistUseCase = MockAddStockToWatchlistUseCase();
    // Single-subscription: events added before the bloc listens are kept.
    watchlistsController = StreamController<List<Watchlist>>();
    when(() => mockWatchlistRepository.watchWatchlists())
        .thenAnswer((_) => watchlistsController.stream);
  });

  tearDown(() {
    // Not awaited: an un-listened controller's close() never completes.
    watchlistsController.close();
  });

  WatchlistBloc buildBloc() => WatchlistBloc(
    mockWatchlistRepository,
    mockCreateWatchlistUseCase,
    mockRenameWatchlistUseCase,
    mockAddStockToWatchlistUseCase,
  );

  /// Subscribes and delivers the first list, as the real repository does.
  Future<void> subscribe(WatchlistBloc bloc, List<Watchlist> watchlists) async {
    bloc.add(const WatchlistSubscriptionRequested());
    watchlistsController.add(watchlists);
    await pumpEventQueue();
  }

  WatchlistState loaded(
    List<Watchlist> watchlists, {
    String? selected,
    String? error,
  }) {
    return WatchlistState(
      status: WatchlistStatus.success,
      watchlists: watchlists,
      selectedWatchlistId: selected,
      errorMessage: error,
    );
  }

  group('subscription', () {
    blocTest<WatchlistBloc, WatchlistState>(
      'emits loading, then the watchlists with the first one selected',
      build: buildBloc,
      act: (bloc) => subscribe(bloc, [tTechWatchlist, tBanksWatchlist]),
      expect: () => [
        WatchlistState(status: WatchlistStatus.loading),
        loaded([tTechWatchlist, tBanksWatchlist], selected: 'tech'),
      ],
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'a stream error emits failure with a message',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const WatchlistSubscriptionRequested());
        watchlistsController.addError(Exception('disk error'));
      },
      expect: () => [
        WatchlistState(status: WatchlistStatus.loading),
        WatchlistState(
          status: WatchlistStatus.failure,
          errorMessage: 'Could not load watchlists',
        ),
      ],
    );
  });

  group('selection', () {
    blocTest<WatchlistBloc, WatchlistState>(
      'selects another watchlist by id',
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist, tBanksWatchlist]);
        bloc.add(const WatchlistSelected('banks'));
      },
      skip: 2, // loading + first list
      expect: () => [
        loaded([tTechWatchlist, tBanksWatchlist], selected: 'banks'),
      ],
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'when the selected watchlist is deleted, selects the first remaining',
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist, tBanksWatchlist]);
        bloc.add(const WatchlistSelected('banks'));
        await pumpEventQueue();
        watchlistsController.add([tTechWatchlist]); // banks was deleted
      },
      skip: 3,
      expect: () => [
        loaded([tTechWatchlist], selected: 'tech'),
      ],
    );
  });

  group('create', () {
    blocTest<WatchlistBloc, WatchlistState>(
      'creates the watchlist and selects it',
      setUp: () {
        // Like the real use case + repository: emit the new list, then return.
        when(() => mockCreateWatchlistUseCase.call(name: 'Energy'))
            .thenAnswer((_) async {
              watchlistsController.add([tTechWatchlist, energy]);
              return energy;
            });
      },
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(const WatchlistCreated('Energy'));
      },
      skip: 2,
      expect: () => [
        loaded([tTechWatchlist, energy], selected: 'tech'),
        loaded([tTechWatchlist, energy], selected: 'energy'),
      ],
      verify: (bloc) {
        expect(bloc.state.selectedWatchlist, energy);
        verify(() => mockCreateWatchlistUseCase.call(name: 'Energy')).called(1);
        verifyNever(() => mockWatchlistRepository.createWatchlist(any()));
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'a failed create keeps the list and selection and sets errorMessage',
      setUp: () {
        when(() => mockCreateWatchlistUseCase.call(name: '')).thenAnswer(
          (_) async =>
              throw const WatchlistException('Watchlist name cannot be empty'),
        );
      },
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(const WatchlistCreated(''));
      },
      skip: 2,
      expect: () => [
        loaded(
          [tTechWatchlist],
          selected: 'tech',
          error: 'Watchlist name cannot be empty',
        ),
      ],
    );
  });

  group('actions', () {
    setUp(() {
      when(
        () => mockRenameWatchlistUseCase.call(
          watchlistId: any(named: 'watchlistId'),
          name: any(named: 'name'),
        ),
      ).thenAnswer((_) async {});
      when(
        () => mockAddStockToWatchlistUseCase.call(
          watchlistId: any(named: 'watchlistId'),
          symbol: any(named: 'symbol'),
        ),
      ).thenAnswer((_) async {});
      when(() => mockWatchlistRepository.deleteWatchlist(any()))
          .thenAnswer((_) async {});
      when(() => mockWatchlistRepository.removeStock(any(), any()))
          .thenAnswer((_) async {});
      when(() => mockWatchlistRepository.moveStock(any(), any(), any()))
          .thenAnswer((_) async {});
    });

    blocTest<WatchlistBloc, WatchlistState>(
      'rename and add go through their use cases; delete, remove and move '
      'call the repository directly',
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist, tBanksWatchlist]);
        bloc
          ..add(const WatchlistRenamed(watchlistId: 'tech', name: 'IT'))
          ..add(const WatchlistDeleted('banks'))
          ..add(const WatchlistStockAdded(watchlistId: 'tech', symbol: 'LT'))
          ..add(const WatchlistStockRemoved(watchlistId: 'tech', symbol: 'TCS'))
          ..add(
            const WatchlistStockMoved(
              watchlistId: 'tech',
              fromIndex: 1,
              toIndex: 0,
            ),
          );
      },
      skip: 2,
      expect: () => <WatchlistState>[], // the list only changes via the stream
      verify: (_) {
        verify(
          () =>
              mockRenameWatchlistUseCase.call(watchlistId: 'tech', name: 'IT'),
        ).called(1);
        verify(
          () => mockAddStockToWatchlistUseCase.call(
            watchlistId: 'tech',
            symbol: 'LT',
          ),
        ).called(1);
        verify(() => mockWatchlistRepository.deleteWatchlist('banks'))
            .called(1);
        verify(() => mockWatchlistRepository.removeStock('tech', 'TCS'))
            .called(1);
        verify(() => mockWatchlistRepository.moveStock('tech', 1, 0)).called(1);
        // The bloc never goes around the use cases to the repository.
        verifyNever(
          () => mockWatchlistRepository.renameWatchlist(any(), any()),
        );
        verifyNever(() => mockWatchlistRepository.addStock(any(), any()));
      },
    );
  });
}
