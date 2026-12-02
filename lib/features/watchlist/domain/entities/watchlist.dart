import 'package:equatable/equatable.dart';

import '../exceptions/watchlist_exception.dart';

/// A named, ordered list of stock symbols.
///
/// Immutable: [symbols] is a read-only copy, and every operation returns a
/// new Watchlist instead of changing this one.
///
/// The entity enforces its own rules. Every Watchlist, including one made by
/// [rename], [addSymbol] or [removeSymbol], goes through the constructor, so
/// an invalid Watchlist cannot exist:
/// * the name is trimmed and never empty,
/// * every symbol is trimmed, upper-case and never empty,
/// * no symbol appears twice.
/// A broken rule throws a [WatchlistException].
class Watchlist extends Equatable {
  Watchlist({
    required this.id,
    required String name,
    required List<String> symbols,
  }) : name = normalizeName(name),
       symbols = _normalizeSymbols(symbols);

  final String id;
  final String name;

  /// Stock symbols in display order. Read-only: calling add/remove on it
  /// throws an UnsupportedError.
  final List<String> symbols;

  /// The watchlist naming rule: trims [name] and rejects an empty result.
  static String normalizeName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const WatchlistException('Watchlist name cannot be empty');
    }
    return trimmed;
  }

  /// The symbol rule: trims and upper-cases [symbol] and rejects an empty
  /// result, so " tcs " and "TCS" are the same stock.
  static String normalizeSymbol(String symbol) {
    final normalized = symbol.trim().toUpperCase();
    if (normalized.isEmpty) {
      throw const WatchlistException('Stock symbol cannot be empty');
    }
    return normalized;
  }

  static List<String> _normalizeSymbols(List<String> symbols) {
    final normalized = <String>[];
    for (final symbol in symbols) {
      final value = normalizeSymbol(symbol);
      if (normalized.contains(value)) {
        throw WatchlistException('Duplicate stock: $value');
      }
      normalized.add(value);
    }
    return List.unmodifiable(normalized);
  }

  /// Whether [symbol] is in this watchlist. " tcs " matches "TCS".
  bool contains(String symbol) {
    return symbols.contains(symbol.trim().toUpperCase());
  }

  /// Returns a copy with a new name. Goes through the constructor, so an
  /// empty name throws and this watchlist stays unchanged.
  Watchlist rename(String newName) {
    return Watchlist(id: id, name: newName, symbols: symbols);
  }

  /// Adds [symbol] (normalized) at the end. A symbol that is already present
  /// is not added again, so a watchlist never contains duplicates.
  Watchlist addSymbol(String symbol) {
    final normalized = normalizeSymbol(symbol);
    if (symbols.contains(normalized)) {
      return Watchlist(id: id, name: name, symbols: symbols);
    }
    return Watchlist(id: id, name: name, symbols: [...symbols, normalized]);
  }

  /// Removes [symbol] (normalized). The other symbols keep their order.
  Watchlist removeSymbol(String symbol) {
    final normalized = normalizeSymbol(symbol);
    return Watchlist(
      id: id,
      name: name,
      symbols: [
        for (final existing in symbols)
          if (existing != normalized) existing,
      ],
    );
  }

  /// Moves the symbol at [fromIndex] so that it ends up at [toIndex].
  /// Throws a RangeError if either index is outside the list.
  Watchlist moveSymbol(int fromIndex, int toIndex) {
    RangeError.checkValidIndex(fromIndex, symbols, 'fromIndex');
    RangeError.checkValidIndex(toIndex, symbols, 'toIndex');

    final reordered = [...symbols];
    final symbol = reordered.removeAt(fromIndex);
    reordered.insert(toIndex, symbol);
    return Watchlist(id: id, name: name, symbols: reordered);
  }

  @override
  List<Object?> get props => [id, name, symbols];
}
