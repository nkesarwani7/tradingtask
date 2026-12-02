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

  test('initial state is empty with status initial', () {
    expect(buildBloc().state, WatchlistState());
  });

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
      'with no watchlists, emits an empty list and no selection',
      build: buildBloc,
      act: (bloc) => subscribe(bloc, []),
      expect: () => [
        WatchlistState(status: WatchlistStatus.loading),
        loaded([]),
      ],
      verify: (bloc) {
        expect(bloc.state.selectedWatchlistId, isNull);
        expect(bloc.state.selectedWatchlist, isNull);
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'subscribes to the repository only once',
      build: buildBloc,
      act: (bloc) {
        bloc.add(const WatchlistSubscriptionRequested());
        bloc.add(const WatchlistSubscriptionRequested());
      },
      verify: (_) {
        verify(() => mockWatchlistRepository.watchWatchlists()).called(1);
      },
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

    test('closing the bloc cancels the repository subscription', () async {
      final bloc = buildBloc();
      await subscribe(bloc, [tTechWatchlist]);
      expect(watchlistsController.hasListener, isTrue);

      await bloc.close();

      expect(watchlistsController.hasListener, isFalse);
    });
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
      'ignores an id that does not exist',
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(const WatchlistSelected('missing'));
      },
      skip: 2,
      expect: () => <WatchlistState>[],
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'keeps the selection when the list changes and it still exists',
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist, tBanksWatchlist]);
        bloc.add(const WatchlistSelected('banks'));
        await pumpEventQueue();
        watchlistsController.add([tBanksWatchlist, tTechWatchlist]);
      },
      skip: 3,
      expect: () => [
        loaded([tBanksWatchlist, tTechWatchlist], selected: 'banks'),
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

    blocTest<WatchlistBloc, WatchlistState>(
      'when the last watchlist is deleted, there is no selection',
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        watchlistsController.add([]);
      },
      skip: 2,
      expect: () => [loaded([])],
      verify: (bloc) => expect(bloc.state.selectedWatchlist, isNull),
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
      'passes the typed name to the use case unchanged (it normalizes)',
      setUp: () {
        when(() => mockCreateWatchlistUseCase.call(name: any(named: 'name')))
            .thenAnswer((_) async => energy);
      },
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(const WatchlistCreated('  Energy  '));
      },
      verify: (_) {
        verify(() => mockCreateWatchlistUseCase.call(name: '  Energy  '))
            .called(1);
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'creating the first watchlist after deleting all selects it',
      setUp: () {
        when(() => mockCreateWatchlistUseCase.call(name: 'Energy'))
            .thenAnswer((_) async {
              watchlistsController.add([energy]);
              return energy;
            });
      },
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, []);
        bloc.add(const WatchlistCreated('Energy'));
      },
      skip: 2,
      expect: () => [
        loaded([energy], selected: 'energy'),
      ],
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

    blocTest<WatchlistBloc, WatchlistState>(
      'the new list from the stream is shown after an action',
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(const WatchlistStockAdded(watchlistId: 'tech', symbol: 'LT'));
        await pumpEventQueue();
        watchlistsController.add([tTechWatchlist.addSymbol('LT')]);
      },
      skip: 2,
      expect: () => [
        loaded([tTechWatchlist.addSymbol('LT')], selected: 'tech'),
      ],
    );
  });

  group('errors', () {
    blocTest<WatchlistBloc, WatchlistState>(
      'an unknown stock from the add use case becomes errorMessage',
      setUp: () {
        when(
          () => mockAddStockToWatchlistUseCase.call(
            watchlistId: 'tech',
            symbol: 'XYZ',
          ),
        ).thenAnswer(
          (_) async => throw const WatchlistException('Unknown stock: XYZ'),
        );
      },
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(const WatchlistStockAdded(watchlistId: 'tech', symbol: 'XYZ'));
      },
      skip: 2,
      expect: () => [
        loaded([tTechWatchlist], selected: 'tech', error: 'Unknown stock: XYZ'),
      ],
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'an invalid name from the rename use case becomes errorMessage',
      setUp: () {
        when(
          () => mockRenameWatchlistUseCase.call(watchlistId: 'tech', name: ' '),
        ).thenAnswer(
          (_) async =>
              throw const WatchlistException('Watchlist name cannot be empty'),
        );
      },
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(const WatchlistRenamed(watchlistId: 'tech', name: ' '));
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

    blocTest<WatchlistBloc, WatchlistState>(
      'a use case error sets errorMessage and leaves the list unchanged',
      setUp: () {
        when(
          () => mockAddStockToWatchlistUseCase.call(
            watchlistId: 'gone',
            symbol: 'TCS',
          ),
        ).thenAnswer(
          (_) async => throw const WatchlistException('Watchlist not found'),
        );
      },
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(const WatchlistStockAdded(watchlistId: 'gone', symbol: 'TCS'));
      },
      skip: 2,
      expect: () => [
        loaded(
          [tTechWatchlist],
          selected: 'tech',
          error: 'Watchlist not found',
        ),
      ],
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'the same error twice is reported twice',
      setUp: () {
        when(() => mockWatchlistRepository.deleteWatchlist('gone')).thenAnswer(
          (_) async => throw const WatchlistException('Watchlist not found'),
        );
      },
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(const WatchlistDeleted('gone'));
        await pumpEventQueue();
        bloc.add(const WatchlistDeleted('gone'));
      },
      skip: 2,
      expect: () => [
        loaded(
          [tTechWatchlist],
          selected: 'tech',
          error: 'Watchlist not found',
        ),
        loaded([tTechWatchlist], selected: 'tech'), // cleared
        loaded(
          [tTechWatchlist],
          selected: 'tech',
          error: 'Watchlist not found',
        ),
      ],
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'an unexpected error shows a general message',
      setUp: () {
        when(() => mockWatchlistRepository.moveStock('tech', 0, 9))
            .thenAnswer((_) async => throw RangeError('bad index'));
      },
      build: buildBloc,
      act: (bloc) async {
        await subscribe(bloc, [tTechWatchlist]);
        bloc.add(
          const WatchlistStockMoved(
            watchlistId: 'tech',
            fromIndex: 0,
            toIndex: 9,
          ),
        );
      },
      skip: 2,
      expect: () => [
        loaded(
          [tTechWatchlist],
          selected: 'tech',
          error: 'Something went wrong. Please try again.',
        ),
      ],
    );
  });

  group('state immutability', () {
    test('watchlists cannot be modified through the state', () {
      final state = WatchlistState(watchlists: [tTechWatchlist]);

      expect(
        () => state.watchlists.add(tBanksWatchlist),
        throwsUnsupportedError,
      );
      expect(() => state.watchlists.clear(), throwsUnsupportedError);
    });

    test('changing the list passed in does not change the state', () {
      final source = [tTechWatchlist];
      final state = WatchlistState(watchlists: source);

      source.add(tBanksWatchlist);

      expect(state.watchlists, [tTechWatchlist]);
    });

    test('copyWith also returns a read-only list', () {
      final state = WatchlistState().copyWith(watchlists: [tTechWatchlist]);

      expect(
        () => state.watchlists.add(tBanksWatchlist),
        throwsUnsupportedError,
      );
    });

    test('selectedWatchlist returns the watchlist with the selected id', () {
      final state = WatchlistState(
        watchlists: [tTechWatchlist, tBanksWatchlist],
        selectedWatchlistId: 'banks',
      );

      expect(state.selectedWatchlist, tBanksWatchlist);
    });
  });

  group('copyWith selection', () {
    final selected = WatchlistState(
      status: WatchlistStatus.success,
      watchlists: [tTechWatchlist],
      selectedWatchlistId: 'tech',
      errorMessage: 'Watchlist not found',
    );

    test('clearSelectedWatchlistId sets the selected id to null', () {
      final cleared = selected.copyWith(clearSelectedWatchlistId: true);

      expect(cleared.selectedWatchlistId, isNull);
      expect(cleared.selectedWatchlist, isNull);
      // Everything else is kept.
      expect(cleared.status, WatchlistStatus.success);
      expect(cleared.watchlists, [tTechWatchlist]);
      expect(cleared.errorMessage, 'Watchlist not found');
    });

    test('clearing wins over a new id passed in the same call', () {
      final cleared = selected.copyWith(
        selectedWatchlistId: 'banks',
        clearSelectedWatchlistId: true,
      );

      expect(cleared.selectedWatchlistId, isNull);
    });

    test('without the flag, a null id keeps the current selection', () {
      expect(selected.copyWith().selectedWatchlistId, 'tech');
      expect(
        selected.copyWith(selectedWatchlistId: 'banks').selectedWatchlistId,
        'banks',
      );
    });
  });
}
