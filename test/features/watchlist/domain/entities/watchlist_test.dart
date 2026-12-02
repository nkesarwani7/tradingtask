import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/features/watchlist/domain/entities/watchlist.dart';
import 'package:tradingtask/features/watchlist/domain/exceptions/watchlist_exception.dart';

void main() {
  Watchlist watchlist(List<String> symbols) =>
      Watchlist(id: 'w1', name: 'Tech', symbols: symbols);

  final throwsWatchlistException = throwsA(isA<WatchlistException>());

  test('addSymbol appends at the end and does not add a duplicate', () {
    expect(watchlist(['TCS']).addSymbol('INFY').symbols, ['TCS', 'INFY']);
    expect(watchlist(['TCS', 'INFY']).addSymbol('TCS').symbols, [
      'TCS',
      'INFY',
    ]);
  });

  test('removeSymbol keeps the other symbols in order', () {
    final result = watchlist(['TCS', 'INFY', 'LT']).removeSymbol('INFY');

    expect(result.symbols, ['TCS', 'LT']);
  });

  test('moveSymbol moves a symbol down or up the list', () {
    expect(watchlist(['A', 'B', 'C', 'D']).moveSymbol(0, 2).symbols, [
      'B',
      'C',
      'A',
      'D',
    ]);
    expect(watchlist(['A', 'B', 'C', 'D']).moveSymbol(3, 1).symbols, [
      'A',
      'D',
      'B',
      'C',
    ]);
  });

  test('the name is trimmed and must not be empty', () {
    final result = watchlist(['TCS']).rename('  Banks  ');
    expect(result.name, 'Banks');
    expect(result.symbols, ['TCS']);

    expect(() => watchlist(['TCS']).rename('   '), throwsWatchlistException);
    expect(
      () => Watchlist(id: 'w', name: ' ', symbols: const []),
      throwsWatchlistException,
    );
  });

  test('symbols are trimmed and upper-cased, and must not be empty or '
      'duplicated', () {
    expect(watchlist([' tcs', 'Infy ']).symbols, ['TCS', 'INFY']);
    expect(watchlist(['TCS']).addSymbol(' tcs ').symbols, ['TCS']);

    expect(() => watchlist(['TCS']).addSymbol(' '), throwsWatchlistException);
    expect(() => watchlist(['TCS', ' tcs ']), throwsWatchlistException);
  });

  test('symbols are read-only and operations return a new watchlist', () {
    final original = watchlist(['TCS', 'INFY']);

    expect(() => original.symbols.add('LT'), throwsUnsupportedError);
    original.addSymbol('LT');
    original.removeSymbol('TCS');
    expect(original, watchlist(['TCS', 'INFY']));
  });
}
