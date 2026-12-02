import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:tradingtask/core/constants/storage_keys.dart';
import 'package:tradingtask/features/watchlist/data/repositories/watchlist_repository_impl.dart';
import 'package:tradingtask/features/watchlist/domain/entities/watchlist.dart';
import 'package:tradingtask/features/watchlist/domain/exceptions/watchlist_exception.dart';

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

  group('first launch', () {
    test('starts with the default watchlist', () async {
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
  });

  group('create, rename and delete', () {
    test('create adds an empty, trimmed watchlist at the end', () async {
      final created = await repository.createWatchlist('  Banks  ');

      final watchlists = await current();
      expect(watchlists.map((w) => w.name), ['My Watchlist', 'Banks']);
      expect(watchlists.last, created);
      expect(created.symbols, isEmpty);
    });

    test('every new watchlist gets its own id', () async {
      final first = await repository.createWatchlist('One');
      final second = await repository.createWatchlist('Two');

      expect(first.id, isNot(second.id));
    });

    test('an empty name is rejected and nothing changes', () async {
      await expectLater(
        repository.createWatchlist('   '),
        throwsA(isA<WatchlistException>()),
      );
      expect(await current(), hasLength(1));
    });

    test('rename changes only the name', () async {
      final created = await repository.createWatchlist('Banks');

      await repository.renameWatchlist(created.id, 'PSU Banks');

      final renamed = (await current()).last;
      expect(renamed.name, 'PSU Banks');
      expect(renamed.id, created.id);
    });

    test('rename rejects an empty name or an unknown id', () async {
      final id = (await current()).single.id;

      await expectLater(
        repository.renameWatchlist(id, ''),
        throwsA(isA<WatchlistException>()),
      );
      await expectLater(
        repository.renameWatchlist('missing', 'Name'),
        throwsA(isA<WatchlistException>()),
      );
    });

    test('delete removes the watchlist', () async {
      final created = await repository.createWatchlist('Banks');

      await repository.deleteWatchlist(created.id);

      expect((await current()).map((w) => w.name), ['My Watchlist']);
    });

    test('deleting the last watchlist leaves no watchlists', () async {
      final id = (await current()).single.id;

      await repository.deleteWatchlist(id);

      expect(await current(), isEmpty);
    });

    test('after deleting every watchlist, a restart does not bring back the '
        'default', () async {
      await repository.deleteWatchlist((await current()).single.id);

      await restart();

      expect(await current(), isEmpty);
    });

    test('deleting an unknown id throws', () async {
      await expectLater(
        repository.deleteWatchlist('missing'),
        throwsA(isA<WatchlistException>()),
      );
    });
  });

  group('stocks', () {
    late String emptyId;

    setUp(() async {
      emptyId = (await repository.createWatchlist('Empty')).id;
    });

    Future<List<String>> symbolsOf(String id) async =>
        (await current()).firstWhere((w) => w.id == id).symbols;

    test('a new watchlist has no stocks', () async {
      expect(await symbolsOf(emptyId), isEmpty);
    });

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

    test('the same stock can be in different watchlists', () async {
      final defaultId = WatchlistRepositoryImpl.defaultWatchlistId;

      await repository.addStock(emptyId, 'TCS'); // TCS is also in the default

      expect(await symbolsOf(emptyId), ['TCS']);
      expect(await symbolsOf(defaultId), contains('TCS'));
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

    test('stock operations on an unknown id throw', () async {
      await expectLater(
        repository.addStock('missing', 'TCS'),
        throwsA(isA<WatchlistException>()),
      );
      await expectLater(
        repository.removeStock('missing', 'TCS'),
        throwsA(isA<WatchlistException>()),
      );
      await expectLater(
        repository.moveStock('missing', 0, 1),
        throwsA(isA<WatchlistException>()),
      );
    });
  });

  group('persistence', () {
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

    test('quick changes without awaiting are saved in order: the newest '
        'snapshot wins', () async {
      final id = WatchlistRepositoryImpl.defaultWatchlistId;

      // Start every change before any of them has finished writing.
      final writes = [
        repository.addStock(id, 'SBIN'),
        repository.removeStock(id, 'RELIANCE'),
        repository.moveStock(id, 4, 0), // SBIN to the top
        repository.renameWatchlist(id, 'Step 1'),
        repository.addStock(id, 'LT'),
        repository.removeStock(id, 'TCS'),
        repository.renameWatchlist(id, 'Final'),
      ];
      await Future.wait(writes);

      await restart();

      final saved = (await current()).single;
      expect(saved.name, 'Final');
      expect(saved.symbols, ['SBIN', 'INFY', 'HDFCBANK', 'ICICIBANK', 'LT']);
    });
  });

  group('loading saved data', () {
    /// Writes [stored] straight into Hive (as corrupted or old data would
    /// look), then creates a fresh repository that loads it.
    Future<void> loadFrom(Object stored) async {
      await repository.dispose();
      await box.put(StorageKeys.watchlistsKey, stored);
      repository = WatchlistRepositoryImpl(box);
    }

    Map<String, Object?> record(String id, Object? name, Object? symbols) => {
      'id': id,
      'name': name,
      'symbols': symbols,
    };

    test('a valid saved watchlist loads unchanged', () async {
      await loadFrom([
        record('a', 'Tech', ['TCS', 'INFY']),
        record('b', 'Banks', ['SBIN']),
      ]);

      final watchlists = await current();
      expect(watchlists.map((w) => w.id), ['a', 'b']);
      expect(watchlists.first.name, 'Tech');
      expect(watchlists.first.symbols, ['TCS', 'INFY']);
      expect(watchlists.last.symbols, ['SBIN']);
    });

    test('lower-case and padded symbols load normalized, in order', () async {
      await loadFrom([
        record('a', 'Tech', [' tcs', 'Infy ', 'LT']),
      ]);

      expect((await current()).single.symbols, ['TCS', 'INFY', 'LT']);
    });

    test('empty, non-text and duplicate symbols are dropped', () async {
      await loadFrom([
        record('a', 'Tech', ['TCS', '', '   ', 42, null, 'tcs', 'INFY', 'TCS']),
      ]);

      expect((await current()).single.symbols, ['TCS', 'INFY']);
    });

    test(
      'an empty or blank name gets the fallback name; valid names stay',
      () async {
        await loadFrom([
          record('a', '', ['TCS']),
          record('b', 'Banks', ['SBIN']),
          record('c', '   ', ['LT']),
        ]);

        final watchlists = await current();
        expect(watchlists.map((w) => w.name), [
          WatchlistRepositoryImpl.fallbackName,
          'Banks',
          WatchlistRepositoryImpl.fallbackName,
        ]);
        // Both repaired watchlists keep their own, distinct ids.
        expect(watchlists.map((w) => w.id), ['a', 'b', 'c']);
        expect(WatchlistRepositoryImpl.fallbackName, 'Imported Watchlist');
      },
    );

    test(
      'a malformed record is skipped; valid records still load in order',
      () async {
        await loadFrom([
          record('a', 'First', ['TCS']),
          'not a map',
          {'name': 'No id', 'symbols': <String>[]},
          record('', 'Empty id', <String>[]),
          {'id': 7, 'name': 'Id not text', 'symbols': <String>[]},
          {'id': 'x', 'symbols': <String>[]}, // no name
          record('y', 42, <String>[]), // name not text
          {'id': 'z', 'name': 'No symbols'},
          record('w', 'Symbols not a list', 'TCS'),
          record('b', 'Second', ['INFY']),
        ]);

        final watchlists = await current();
        expect(watchlists.map((w) => w.name), ['First', 'Second']);
      },
    );

    test('a later record with an already used id is skipped', () async {
      await loadFrom([
        record('a', 'First', ['TCS']),
        record('a', 'Same id', ['INFY']),
      ]);

      expect((await current()).single.name, 'First');
    });

    test('if every record is malformed, the collection is empty', () async {
      await loadFrom([
        'bad',
        42,
        {'id': ''},
      ]);

      expect(await current(), isEmpty);
    });

    test('a stored value that is not a list loads as empty', () async {
      await loadFrom('not a list');

      expect(await current(), isEmpty);
    });

    test('loading does not write anything back to Hive', () async {
      final stored = [
        record('a', '', [' tcs', 'TCS', '']),
        'not a map',
      ];

      await loadFrom(stored);
      await current();

      expect(box.get(StorageKeys.watchlistsKey), stored);
    });

    test(
      'the repaired snapshot is saved with the next normal change',
      () async {
        await loadFrom([
          record('a', '', [' tcs', 'TCS', 'infy']),
          'not a map',
        ]);

        await repository.addStock('a', 'LT');
        await restart();

        final saved = (await current()).single;
        expect(saved.name, WatchlistRepositoryImpl.fallbackName);
        expect(saved.symbols, ['TCS', 'INFY', 'LT']);
        expect(box.get(StorageKeys.watchlistsKey), hasLength(1));
      },
    );
  });

  group('watchWatchlists stream', () {
    test('a new subscriber immediately receives the current watchlists', () {
      expect(
        repository.watchWatchlists(),
        emits(predicate<List<Watchlist>>((list) => list.length == 1)),
      );
    });

    test('later changes are emitted after the current value', () async {
      final events = <List<Watchlist>>[];
      final subscription = repository.watchWatchlists().listen(events.add);

      await repository.createWatchlist('Banks');
      await pumpEventQueue();

      expect(events.map((list) => list.length), [1, 2]);
      await subscription.cancel();
    });

    test('every subscriber receives every change', () async {
      final first = <List<Watchlist>>[];
      final second = <List<Watchlist>>[];
      final subscription1 = repository.watchWatchlists().listen(first.add);
      final subscription2 = repository.watchWatchlists().listen(second.add);

      await repository.createWatchlist('Banks');
      await pumpEventQueue();

      expect(first, hasLength(2));
      expect(second, hasLength(2));
      await subscription1.cancel();
      await subscription2.cancel();
    });

    test('an operation that changes nothing emits nothing', () async {
      final id = WatchlistRepositoryImpl.defaultWatchlistId;
      final events = <List<Watchlist>>[];
      final subscription = repository.watchWatchlists().listen(events.add);

      await repository.addStock(id, 'TCS'); // already in the default list
      await repository.moveStock(id, 1, 1); // same position
      await pumpEventQueue();

      expect(events, hasLength(1)); // only the initial value
      await subscription.cancel();
    });

    test('emitted collections cannot be modified by callers', () async {
      final watchlists = await current();

      expect(
        () => watchlists.add(Watchlist(id: 'x', name: 'x', symbols: const [])),
        throwsUnsupportedError,
      );
      expect(() => watchlists.removeAt(0), throwsUnsupportedError);
      expect(() => watchlists.first.symbols.add('LT'), throwsUnsupportedError);
    });

    test('dispose closes the stream for existing subscribers', () async {
      final stream = repository.watchWatchlists();
      final done = expectLater(stream, emitsInOrder([anything, emitsDone]));

      await pumpEventQueue(); // let the subscriber receive the current value
      await repository.dispose();

      await done;
    });
  });
}
