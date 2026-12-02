import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/market/data/datasources/stock_catalog.dart';
import 'package:tradingtask/features/watchlist/domain/exceptions/watchlist_exception.dart';
import 'package:tradingtask/features/watchlist/domain/usecases/add_stock_to_watchlist_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with two mocks: the watchlist repository (where the stock is
// added) and the market repository (which stocks exist).
void main() {
  late MockWatchlistRepository mockWatchlistRepository;
  late MockMarketRepository mockMarketRepository;
  late AddStockToWatchlistUseCase addStockToWatchlistUseCase;

  setUp(() {
    mockWatchlistRepository = MockWatchlistRepository();
    mockMarketRepository = MockMarketRepository();
    addStockToWatchlistUseCase = AddStockToWatchlistUseCase(
      mockWatchlistRepository,
      mockMarketRepository,
    );

    when(() => mockMarketRepository.stocks).thenReturn(stockCatalog);
    when(() => mockWatchlistRepository.addStock(any(), any()))
        .thenAnswer((_) async {});
  });

  test('adds a known stock to the watchlist', () async {
    // Act
    await addStockToWatchlistUseCase(watchlistId: 'tech', symbol: 'TCS');

    // Assert
    verify(() => mockWatchlistRepository.addStock('tech', 'TCS')).called(1);
    verifyNoMoreInteractions(mockWatchlistRepository);
  });

  test(
    'lower-case and padded input is stored as the canonical symbol',
    () async {
      await addStockToWatchlistUseCase(watchlistId: 'tech', symbol: ' tcs ');
      await addStockToWatchlistUseCase(watchlistId: 'tech', symbol: 'AxisBank');

      verify(() => mockWatchlistRepository.addStock('tech', 'TCS')).called(1);
      verify(() => mockWatchlistRepository.addStock('tech', 'AXISBANK'))
          .called(1);
    },
  );

  test('an unknown stock is rejected and never reaches the watchlist '
      'repository', () async {
    await expectLater(
      addStockToWatchlistUseCase(watchlistId: 'tech', symbol: 'xyz'),
      throwsA(
        isA<WatchlistException>().having(
          (e) => e.message,
          'message',
          'Unknown stock: XYZ',
        ),
      ),
    );
    verifyNever(() => mockWatchlistRepository.addStock(any(), any()));
  });

  test('an empty symbol is rejected and never reaches the watchlist '
      'repository', () async {
    await expectLater(
      addStockToWatchlistUseCase(watchlistId: 'tech', symbol: '   '),
      throwsA(isA<WatchlistException>()),
    );
    verifyNever(() => mockWatchlistRepository.addStock(any(), any()));
  });

  test('rethrows errors from the watchlist repository', () async {
    when(() => mockWatchlistRepository.addStock('missing', 'TCS'))
        .thenThrow(const WatchlistException('Watchlist not found'));

    await expectLater(
      addStockToWatchlistUseCase(watchlistId: 'missing', symbol: 'TCS'),
      throwsA(
        isA<WatchlistException>().having(
          (e) => e.message,
          'message',
          'Watchlist not found',
        ),
      ),
    );
  });
}
