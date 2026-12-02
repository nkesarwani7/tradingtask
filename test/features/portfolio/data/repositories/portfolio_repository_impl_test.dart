import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/core/constants/storage_keys.dart';
import 'package:tradingtask/features/portfolio/data/repositories/portfolio_repository_impl.dart';
import 'package:tradingtask/features/portfolio/domain/entities/holding.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/entities/portfolio.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/portfolio_storage_exception.dart';

import '../../../../helpers/test_data.dart';

// Most tests use a real Hive box in a temporary folder, so saving and
// restarting are tested for real. Tests that need Hive to fail use a MockBox.
void main() {
  final t1 = DateTime(2026, 12, 2, 10, 0);
  final t2 = DateTime(2026, 12, 2, 10, 5);
  final t3 = DateTime(2026, 12, 2, 10, 10);
  final t4 = DateTime(2026, 12, 2, 10, 15);

  Order order(
    String id,
    String symbol,
    OrderSide side,
    int qty,
    int price,
    DateTime at,
  ) {
    return Order(
      id: id,
      symbol: symbol,
      side: side,
      quantity: qty,
      pricePaise: price,
      executedAt: at,
    );
  }

  /// Buy 3 TCS @ ₹100.00, buy 2 INFY @ ₹150.05, buy 1 TCS @ ₹100.05,
  /// sell 1 TCS @ ₹110.00. Leaves TCS 3 (40005 × 3/4 = 30003.75 → 30004)
  /// and INFY 2 (30010).
  Portfolio samplePortfolio() {
    return Portfolio.initial()
        .execute(order('o1', 'TCS', OrderSide.buy, 3, 10000, t1))
        .execute(order('o2', 'INFY', OrderSide.buy, 2, 15005, t2))
        .execute(order('o3', 'TCS', OrderSide.buy, 1, 10005, t3))
        .execute(order('o4', 'TCS', OrderSide.sell, 1, 11000, t4));
  }

  /// What samplePortfolio() looks like in Hive. A new copy on every call,
  /// so a test can break one field without affecting other tests.
  Map<String, dynamic> validRecord() {
    return {
      'cashPaise': 100000000 - 30000 - 30010 - 10005 + 11000,
      // <dynamic> so a test can replace an item with a non-map value.
      'holdings': <dynamic>[
        {'symbol': 'TCS', 'quantity': 3, 'totalInvestedPaise': 30004},
        {'symbol': 'INFY', 'quantity': 2, 'totalInvestedPaise': 30010},
      ],
      'orders': <dynamic>[
        {
          'id': 'o4',
          'symbol': 'TCS',
          'side': 'sell',
          'quantity': 1,
          'pricePaise': 11000,
          'executedAtMicros': t4.microsecondsSinceEpoch,
        },
        {
          'id': 'o3',
          'symbol': 'TCS',
          'side': 'buy',
          'quantity': 1,
          'pricePaise': 10005,
          'executedAtMicros': t3.microsecondsSinceEpoch,
        },
        {
          'id': 'o2',
          'symbol': 'INFY',
          'side': 'buy',
          'quantity': 2,
          'pricePaise': 15005,
          'executedAtMicros': t2.microsecondsSinceEpoch,
        },
        {
          'id': 'o1',
          'symbol': 'TCS',
          'side': 'buy',
          'quantity': 3,
          'pricePaise': 10000,
          'executedAtMicros': t1.microsecondsSinceEpoch,
        },
      ],
    };
  }

  TypeMatcher<PortfolioStorageException> storageError(String message) =>
      isA<PortfolioStorageException>().having(
        (e) => e.message,
        'message',
        message,
      );

  group('with a real Hive box', () {
    late Directory hiveFolder;
    late Box<dynamic> box;
    late PortfolioRepositoryImpl repository;

    setUp(() async {
      hiveFolder = await Directory.systemTemp.createTemp('portfolio_test_');
      Hive.init(hiveFolder.path);
      box = await Hive.openBox(StorageKeys.portfolioBox);
      repository = PortfolioRepositoryImpl(box);
    });

    tearDown(() async {
      await repository.dispose();
      await Hive.close();
      await hiveFolder.delete(recursive: true);
    });

    Future<PortfolioRepositoryImpl> restart() async {
      await repository.dispose();
      await box.close();
      box = await Hive.openBox(StorageKeys.portfolioBox);
      repository = PortfolioRepositoryImpl(box);
      return repository;
    }

    /// Writes [record] straight into Hive (as if saved by an earlier run),
    /// then restarts, so the repository reads it back from disk.
    Future<PortfolioRepositoryImpl> restartWith(Object record) async {
      await box.put(StorageKeys.portfolioKey, record);
      return restart();
    }

    /// The record as it is on disk right now.
    Future<Object?> recordOnDisk() async {
      await box.close();
      box = await Hive.openBox(StorageKeys.portfolioBox);
      return box.get(StorageKeys.portfolioKey);
    }

    test('first launch starts with the initial ₹10,00,000 portfolio', () {
      expect(repository.portfolio, Portfolio.initial());
      expect(repository.portfolio.cashPaise, 100000000);
    });

    test(
      'saving stores cash, holdings and orders together in one record',
      () async {
        expect(box.containsKey(StorageKeys.portfolioKey), isFalse);

        await repository.savePortfolio(samplePortfolio());

        expect(box.keys, [StorageKeys.portfolioKey]);
        expect(await recordOnDisk(), equals(validRecord()));
      },
    );

    test(
      'restores cash, holdings and orders exactly after a restart',
      () async {
        await repository.savePortfolio(samplePortfolio());

        await restart();

        final restored = repository.portfolio;
        expect(restored, samplePortfolio());
        expect(restored.holdings, [
          Holding(symbol: 'TCS', quantity: 3, totalInvestedPaise: 30004),
          Holding(symbol: 'INFY', quantity: 2, totalInvestedPaise: 30010),
        ]);
        expect(restored.orders.map((o) => o.id), ['o4', 'o3', 'o2', 'o1']);
        expect(restored.orders.map((o) => o.executedAt), [t4, t3, t2, t1]);
      },
    );

    group('an invalid saved record', () {
      Map<String, dynamic> change(void Function(Map<String, dynamic>) edit) {
        final record = validRecord();
        edit(record);
        return record;
      }

      final invalidRecords = <String, Object Function()>{
        'missing cashPaise': () => change((r) => r.remove('cashPaise')),
        'cashPaise as text': () => change((r) => r['cashPaise'] = '99940985'),
        'negative cashPaise': () => change((r) => r['cashPaise'] = -1),
      };

      for (final MapEntry(key: description, value: build)
          in invalidRecords.entries) {
        test('$description: storage error, no fallback, record kept', () async {
          final badRecord = build();
          await restartWith(badRecord);

          expect(
            () => repository.portfolio,
            throwsA(storageError(PortfolioRepositoryImpl.loadFailedMessage)),
          );
          await expectLater(
            repository.savePortfolio(Portfolio.initial()),
            throwsA(isA<PortfolioStorageException>()),
          );
          // The bad record is never overwritten.
          expect(await recordOnDisk(), equals(badRecord));
        });
      }
    });
  });

  group('with a mocked Hive box', () {
    late MockBox box;
    late PortfolioRepositoryImpl repository;

    setUp(() {
      box = MockBox();
      when(() => box.get(StorageKeys.portfolioKey)).thenReturn(null);
      when(() => box.put(any<dynamic>(), any<dynamic>()))
          .thenAnswer((_) async {});
      repository = PortfolioRepositoryImpl(box);
    });

    tearDown(() => repository.dispose());

    test('a failed write changes nothing and emits nothing', () async {
      when(() => box.put(any<dynamic>(), any<dynamic>()))
          .thenThrow(HiveError('disk full'));
      final emitted = <Portfolio>[];
      repository.watchPortfolio().listen(emitted.add);

      await expectLater(
        repository.savePortfolio(samplePortfolio()),
        throwsA(storageError(PortfolioRepositoryImpl.saveFailedMessage)),
      );
      await pumpEventQueue();

      expect(repository.portfolio, Portfolio.initial());
      expect(emitted, [Portfolio.initial()]);
    });

    test(
      'watchPortfolio emits the current portfolio, then every save',
      () async {
        final emitted = <Portfolio>[];
        repository.watchPortfolio().listen(emitted.add);

        await repository.savePortfolio(samplePortfolio());
        await pumpEventQueue();

        expect(emitted, [Portfolio.initial(), samplePortfolio()]);
      },
    );
  });
}
