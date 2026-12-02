import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:tradingtask/core/constants/storage_keys.dart';
import 'package:tradingtask/features/watchlist/data/repositories/watchlist_repository_impl.dart';
import 'package:tradingtask/features/watchlist/domain/entities/watchlist.dart';

// Uses a real Hive box in a temporary folder, so saving and restarting are
// tested for real. "Restart" = close the box, reopen it, and create a new
// repository from what is on disk.
void main() {
  late Directory hiveFolder;
  late Box<dynamic> box;
  late WatchlistRepositoryImpl repository;

  setUp(() async {
    hiveFolder = await Directory.systemTemp.createTemp('watchlist_test_');
    Hive.init(hiveFolder.path);
    box = await Hive.openBox(StorageKeys.watchlistsBox);
    repository = WatchlistRepositoryImpl(box);
  });

  tearDown(() async {
    await repository.dispose();
    await Hive.close();
    await hiveFolder.delete(recursive: true);
  });

  Future<WatchlistRepositoryImpl> restart() async {
    await repository.dispose();
    await box.close();
    box = await Hive.openBox(StorageKeys.watchlistsBox);
    repository = WatchlistRepositoryImpl(box);
    return repository;
  }

  Future<List<Watchlist>> current() => repository.watchWatchlists().first;

  test('first launch starts with the default watchlist', () async {
    final watchlists = await current();

    expect(watchlists, hasLength(1));
    expect(watchlists.single.name, 'My Watchlist');
    expect(watchlists.single.symbols, [
      'RELIANCE',
      'TCS',
      'INFY',
      'HDFCBANK',
      'ICICIBANK',
    ]);
  });

  group('create, rename and delete', () {
    test('create adds an empty, trimmed watchlist at the end', () async {
      final created = await repository.createWatchlist('  Banks  ');

      final watchlists = await current();
      expect(watchlists.map((w) => w.name), ['My Watchlist', 'Banks']);
      expect(watchlists.last, created);
      expect(created.symbols, isEmpty);
    });

    test('rename changes only the name', () async {
      final created = await repository.createWatchlist('Banks');

      await repository.renameWatchlist(created.id, 'PSU Banks');

      final renamed = (await current()).last;
      expect(renamed.name, 'PSU Banks');
      expect(renamed.id, created.id);
    });

    test('delete removes the watchlist; deleting the last one leaves none, '
        'even after a restart', () async {
      final created = await repository.createWatchlist('Banks');

      await repository.deleteWatchlist(created.id);
      expect((await current()).map((w) => w.name), ['My Watchlist']);

      await repository.deleteWatchlist((await current()).single.id);
      expect(await current(), isEmpty);

      await restart();
      expect(await current(), isEmpty);
    });
  });

  group('stocks', () {
    late String emptyId;

    setUp(() async {
      emptyId = (await repository.createWatchlist('Empty')).id;
    });

    Future<List<String>> symbolsOf(String id) async =>
        (await current()).firstWhere((w) => w.id == id).symbols;

    test('add appends and remove deletes, keeping order', () async {
      await repository.addStock(emptyId, 'TCS');
      await repository.addStock(emptyId, 'INFY');
      await repository.addStock(emptyId, 'LT');
      await repository.removeStock(emptyId, 'INFY');

      expect(await symbolsOf(emptyId), ['TCS', 'LT']);
    });

    test('adding a stock twice does not create a duplicate', () async {
      await repository.addStock(emptyId, 'TCS');
      await repository.addStock(emptyId, 'TCS');

      expect(await symbolsOf(emptyId), ['TCS']);
    });

    test('moveStock reorders only that watchlist', () async {
      final defaultId = WatchlistRepositoryImpl.defaultWatchlistId;

      await repository.moveStock(defaultId, 0, 4); // RELIANCE to the end

      expect(await symbolsOf(defaultId), [
        'TCS',
        'INFY',
        'HDFCBANK',
        'ICICIBANK',
        'RELIANCE',
      ]);
      expect(await symbolsOf(emptyId), isEmpty);
    });
  });

  test('names, stocks and order survive a restart', () async {
    final defaultId = WatchlistRepositoryImpl.defaultWatchlistId;
    final banks = await repository.createWatchlist('Banks');
    await repository.addStock(banks.id, 'SBIN');
    await repository.addStock(banks.id, 'AXISBANK');
    await repository.addStock(banks.id, 'HDFCBANK');
    await repository.moveStock(banks.id, 2, 0);
    await repository.renameWatchlist(defaultId, 'Favourites');
    await repository.removeStock(defaultId, 'INFY');
    final before = await current();

    await restart();

    final after = await current();
    expect(after, before);
    expect(after.map((w) => w.name), ['Favourites', 'Banks']);
    expect(after.last.symbols, ['HDFCBANK', 'SBIN', 'AXISBANK']);
  });

  test(
    'a malformed saved record is skipped; valid records still load',
    () async {
      // Written straight into Hive, as corrupted data would look.
      await repository.dispose();
      await box.put(StorageKeys.watchlistsKey, [
        {
          'id': 'a',
          'name': 'First',
          'symbols': ['TCS'],
        },
        'not a map',
        {'name': 'No id', 'symbols': <String>[]},
        {
          'id': 'b',
          'name': 'Second',
          'symbols': ['INFY'],
        },
      ]);
      repository = WatchlistRepositoryImpl(box);

      final watchlists = await current();
      expect(watchlists.map((w) => w.name), ['First', 'Second']);
    },
  );

  test(
    'watchWatchlists emits the current watchlists, then every change',
    () async {
      final events = <List<Watchlist>>[];
      final subscription = repository.watchWatchlists().listen(events.add);

      await repository.createWatchlist('Banks');
      await pumpEventQueue();

      expect(events.map((list) => list.length), [1, 2]);
      await subscription.cancel();
    },
  );
}
