import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/features/watchlist/domain/entities/watchlist.dart';
import 'package:tradingtask/features/watchlist/domain/exceptions/watchlist_exception.dart';

void main() {
  Watchlist watchlist(List<String> symbols) =>
      Watchlist(id: 'w1', name: 'Tech', symbols: symbols);

  group('immutability', () {
    test('symbols cannot be modified through the entity', () {
      final tech = watchlist(['TCS', 'INFY']);

      expect(() => tech.symbols.add('LT'), throwsUnsupportedError);
      expect(() => tech.symbols.remove('TCS'), throwsUnsupportedError);
      expect(() => tech.symbols[0] = 'LT', throwsUnsupportedError);
    });

    test('changing the list passed in does not change the entity', () {
      final source = ['TCS', 'INFY'];
      final tech = watchlist(source);

      source.add('LT');

      expect(tech.symbols, ['TCS', 'INFY']);
    });

    test('every operation returns a new instance and leaves the original', () {
      final original = watchlist(['TCS', 'INFY']);

      final results = [
        original.rename('New'),
        original.addSymbol('LT'),
        original.addSymbol('TCS'), // duplicate: no change, still a new object
        original.removeSymbol('TCS'),
        original.moveSymbol(0, 1),
      ];

      for (final result in results) {
        expect(identical(result, original), isFalse);
      }
      expect(original, watchlist(['TCS', 'INFY']));
    });
  });

  group('adding and removing', () {
    test('addSymbol appends at the end', () {
      expect(watchlist(['TCS']).addSymbol('INFY').symbols, ['TCS', 'INFY']);
    });

    test('addSymbol does not add a duplicate', () {
      final result = watchlist(['TCS', 'INFY']).addSymbol('TCS');

      expect(result.symbols, ['TCS', 'INFY']);
      expect(result, watchlist(['TCS', 'INFY']));
    });

    test('removeSymbol keeps the other symbols in order', () {
      final result = watchlist(['TCS', 'INFY', 'LT']).removeSymbol('INFY');

      expect(result.symbols, ['TCS', 'LT']);
    });

    test('removing a symbol that is not there changes nothing', () {
      expect(watchlist(['TCS']).removeSymbol('LT'), watchlist(['TCS']));
    });
  });

  group('moveSymbol', () {
    test('moves a symbol down the list', () {
      final result = watchlist(['A', 'B', 'C', 'D']).moveSymbol(0, 2);
      expect(result.symbols, ['B', 'C', 'A', 'D']);
    });

    test('moves a symbol up the list', () {
      final result = watchlist(['A', 'B', 'C', 'D']).moveSymbol(3, 1);
      expect(result.symbols, ['A', 'D', 'B', 'C']);
    });

    test('moving to the same position changes nothing', () {
      expect(watchlist(['A', 'B']).moveSymbol(1, 1), watchlist(['A', 'B']));
    });

    test('an index outside the list throws a RangeError', () {
      expect(() => watchlist(['A', 'B']).moveSymbol(0, 2), throwsRangeError);
      expect(() => watchlist(['A', 'B']).moveSymbol(-1, 0), throwsRangeError);
    });
  });

  test('rename trims the name and keeps id and symbols', () {
    final result = watchlist(['TCS']).rename('  Banks  ');

    expect(result.name, 'Banks');
    expect(result.id, 'w1');
    expect(result.symbols, ['TCS']);
  });

  test('watchlists with the same values are equal', () {
    expect(watchlist(['TCS', 'INFY']), watchlist(['TCS', 'INFY']));
    expect(watchlist(['TCS', 'INFY']), isNot(watchlist(['INFY', 'TCS'])));
  });

  group('name rule', () {
    final throwsWatchlistException = throwsA(isA<WatchlistException>());

    test('normalizeName trims the name', () {
      expect(Watchlist.normalizeName('  Banks  '), 'Banks');
    });

    test('normalizeName rejects empty and whitespace-only names', () {
      expect(() => Watchlist.normalizeName(''), throwsWatchlistException);
      expect(() => Watchlist.normalizeName('   '), throwsWatchlistException);
    });

    test('the constructor trims the name', () {
      expect(
        Watchlist(id: 'w', name: '  Banks  ', symbols: const []).name,
        'Banks',
      );
    });

    test('the constructor rejects an empty name', () {
      expect(
        () => Watchlist(id: 'w', name: ' ', symbols: const []),
        throwsWatchlistException,
      );
    });

    test('rename rejects an empty name and leaves the original unchanged', () {
      final tech = watchlist(['TCS']);

      expect(() => tech.rename(''), throwsWatchlistException);
      expect(() => tech.rename('   '), throwsWatchlistException);
      expect(tech.name, 'Tech');
    });
  });

  group('symbol rule', () {
    final throwsWatchlistException = throwsA(isA<WatchlistException>());

    test('normalizeSymbol trims and upper-cases', () {
      expect(Watchlist.normalizeSymbol(' tcs '), 'TCS');
    });

    test('normalizeSymbol rejects empty and whitespace-only symbols', () {
      expect(() => Watchlist.normalizeSymbol(''), throwsWatchlistException);
      expect(() => Watchlist.normalizeSymbol('  '), throwsWatchlistException);
    });

    test('addSymbol stores the normalized symbol', () {
      expect(watchlist(['TCS']).addSymbol(' infy ').symbols, ['TCS', 'INFY']);
    });

    test('addSymbol treats " tcs " as the existing TCS: no duplicate', () {
      expect(watchlist(['TCS']).addSymbol(' tcs ').symbols, ['TCS']);
    });

    test('addSymbol rejects an empty symbol and leaves the original', () {
      final tech = watchlist(['TCS']);

      expect(() => tech.addSymbol(' '), throwsWatchlistException);
      expect(tech.symbols, ['TCS']);
    });

    test('removeSymbol normalizes too', () {
      expect(watchlist(['TCS', 'INFY']).removeSymbol(' tcs ').symbols, [
        'INFY',
      ]);
    });

    test('removeSymbol rejects an empty symbol', () {
      expect(
        () => watchlist(['TCS']).removeSymbol(''),
        throwsWatchlistException,
      );
    });

    test('contains matches regardless of case and spaces', () {
      expect(watchlist(['TCS']).contains(' tcs '), isTrue);
      expect(watchlist(['TCS']).contains('INFY'), isFalse);
    });

    test('the constructor normalizes symbols and keeps their order', () {
      expect(watchlist([' tcs', 'Infy ', 'LT']).symbols, ['TCS', 'INFY', 'LT']);
    });

    test('the constructor rejects empty or duplicate symbols', () {
      expect(() => watchlist(['TCS', '']), throwsWatchlistException);
      expect(() => watchlist(['TCS', ' tcs ']), throwsWatchlistException);
    });

    test('normalized symbols are still read-only', () {
      final tech = watchlist([' tcs ']);

      expect(() => tech.symbols.add('LT'), throwsUnsupportedError);
    });
  });
}
