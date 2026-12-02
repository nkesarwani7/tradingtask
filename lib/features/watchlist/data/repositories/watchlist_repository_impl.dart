import 'dart:async';

import 'package:hive_ce/hive_ce.dart';

import '../../../../core/constants/storage_keys.dart';
import '../../domain/entities/watchlist.dart';
import '../../domain/exceptions/watchlist_exception.dart';
import '../../domain/repositories/watchlist_repository.dart';

/// Stores all watchlists as one Hive record: an ordered list of plain maps,
/// `[{id, name, symbols: [...]}, ...]`. One record keeps both the order of
/// the watchlists and the order of stocks inside each one.
///
/// Every change follows the same three steps, all before any `await`:
///   1. build a new read-only snapshot from the latest one in memory,
///   2. emit it to subscribers,
///   3. pass it to `box.put`.
/// hive_ce queues writes in the order `put` is called, so a newer snapshot
/// is always written after an older one and can never be overwritten by it.
class WatchlistRepositoryImpl implements WatchlistRepository {
  WatchlistRepositoryImpl(this._box) {
    _watchlists = _load();
  }

  static const defaultWatchlistId = 'my-watchlist';
  static const defaultSymbols = [
    'RELIANCE',
    'TCS',
    'INFY',
    'HDFCBANK',
    'ICICIBANK',
  ];

  /// Name given to a stored watchlist whose saved name is empty.
  static const fallbackName = 'Imported Watchlist';

  final Box<dynamic> _box;
  final _changes = StreamController<List<Watchlist>>.broadcast();

  /// The latest snapshot. Always a read-only list of immutable watchlists.
  late List<Watchlist> _watchlists;

  @override
  Stream<List<Watchlist>> watchWatchlists() {
    // Stream.multi gives each subscriber its own stream. The current
    // snapshot is sent and the change listener is attached in the same
    // synchronous step, so no change can be missed in between.
    return Stream.multi((subscriber) {
      subscriber.add(_watchlists);
      final subscription = _changes.stream.listen(
        subscriber.add,
        onDone: subscriber.close,
      );
      subscriber.onCancel = subscription.cancel;
    });
  }

  @override
  Future<Watchlist> createWatchlist(String name) async {
    // The Watchlist constructor applies the naming rule (and throws).
    final watchlist = Watchlist(id: _newId(), name: name, symbols: const []);
    await _save([..._watchlists, watchlist]);
    return watchlist;
  }

  @override
  Future<void> renameWatchlist(String watchlistId, String name) async {
    await _change(watchlistId, (watchlist) => watchlist.rename(name));
  }

  @override
  Future<void> deleteWatchlist(String watchlistId) async {
    _indexOf(watchlistId); // throws if the watchlist does not exist
    await _save([
      for (final watchlist in _watchlists)
        if (watchlist.id != watchlistId) watchlist,
    ]);
  }

  @override
  Future<void> addStock(String watchlistId, String symbol) async {
    await _change(watchlistId, (watchlist) => watchlist.addSymbol(symbol));
  }

  @override
  Future<void> removeStock(String watchlistId, String symbol) async {
    await _change(watchlistId, (watchlist) => watchlist.removeSymbol(symbol));
  }

  @override
  Future<void> moveStock(String watchlistId, int fromIndex, int toIndex) async {
    await _change(
      watchlistId,
      (watchlist) => watchlist.moveSymbol(fromIndex, toIndex),
    );
  }

  @override
  Future<void> dispose() => _changes.close();

  /// Applies [update] to one watchlist. Does nothing if the result is equal
  /// to the current watchlist (e.g. adding a stock that is already there).
  Future<void> _change(
    String watchlistId,
    Watchlist Function(Watchlist watchlist) update,
  ) {
    final index = _indexOf(watchlistId);
    final updated = update(_watchlists[index]);
    if (updated == _watchlists[index]) return Future.value();

    final next = [..._watchlists];
    next[index] = updated;
    return _save(next);
  }

  /// Replaces the snapshot, emits it and writes it to Hive. Runs
  /// synchronously up to the returned Future, which is what keeps the
  /// Hive writes in the same order as the changes.
  Future<void> _save(List<Watchlist> watchlists) {
    _watchlists = List.unmodifiable(watchlists);
    _changes.add(_watchlists);
    return _box.put(StorageKeys.watchlistsKey, _toStorage(_watchlists));
  }

  /// No record yet means first launch: start with the default watchlist.
  /// It is kept in memory only and saved with the first change. A stored
  /// empty list means the user deleted every watchlist, so no default.
  ///
  /// Loading is forgiving: each stored watchlist is repaired if possible and
  /// skipped if not, so one damaged record never stops the others from
  /// loading. Nothing is written here; the repaired snapshot is saved with
  /// the next normal change.
  List<Watchlist> _load() {
    final stored = _box.get(StorageKeys.watchlistsKey);
    if (stored == null) {
      return List.unmodifiable([
        Watchlist(
          id: defaultWatchlistId,
          name: 'My Watchlist',
          symbols: defaultSymbols,
        ),
      ]);
    }
    if (stored is! List) return const [];

    final watchlists = <Watchlist>[];
    for (final item in stored) {
      final watchlist = _fromStorage(item);
      if (watchlist == null) continue;
      // Ids must stay unique: a later record with a used id is skipped.
      if (watchlists.any((loaded) => loaded.id == watchlist.id)) continue;
      watchlists.add(watchlist);
    }
    return List.unmodifiable(watchlists);
  }

  int _indexOf(String watchlistId) {
    final index = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (index == -1) throw const WatchlistException('Watchlist not found');
    return index;
  }

  /// A timestamp id, increased by one if it is already taken.
  String _newId() {
    var id = DateTime.now().microsecondsSinceEpoch;
    while (_watchlists.any((watchlist) => watchlist.id == '$id')) {
      id++;
    }
    return '$id';
  }

  List<Map<String, dynamic>> _toStorage(List<Watchlist> watchlists) {
    return [
      for (final watchlist in watchlists)
        {
          'id': watchlist.id,
          'name': watchlist.name,
          'symbols': watchlist.symbols,
        },
    ];
  }

  /// Turns one stored map back into a Watchlist, repairing what can be
  /// repaired so the strict Watchlist constructor accepts it:
  /// * an empty or blank name becomes [fallbackName],
  /// * symbols are normalized; empty, non-text and duplicate ones are dropped.
  /// Returns null (skip this record) if a required field is missing or has
  /// the wrong type: id (non-empty text), name (text) or symbols (a list).
  Watchlist? _fromStorage(Object? item) {
    if (item is! Map) return null;
    final id = item['id'];
    final name = item['name'];
    final storedSymbols = item['symbols'];
    if (id is! String || id.trim().isEmpty) return null;
    if (name is! String || storedSymbols is! List) return null;

    return Watchlist(
      id: id,
      name: name.trim().isEmpty ? fallbackName : name,
      symbols: _validSymbols(storedSymbols),
    );
  }

  /// Keeps the stored symbols that pass the Watchlist symbol rule, normalized,
  /// in their original order and without duplicates.
  List<String> _validSymbols(List<dynamic> storedSymbols) {
    final symbols = <String>[];
    for (final symbol in storedSymbols) {
      if (symbol is! String || symbol.trim().isEmpty) continue;
      final normalized = Watchlist.normalizeSymbol(symbol);
      if (!symbols.contains(normalized)) symbols.add(normalized);
    }
    return symbols;
  }
}
