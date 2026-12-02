import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/watchlist/domain/exceptions/watchlist_exception.dart';
import 'package:tradingtask/features/watchlist/domain/usecases/rename_watchlist_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with a mock: RenameWatchlistUseCase depends on
// WatchlistRepository, so we give it a mock and control what it does.
void main() {
  late MockWatchlistRepository mockWatchlistRepository;
  late RenameWatchlistUseCase renameWatchlistUseCase;

  setUp(() {
    mockWatchlistRepository = MockWatchlistRepository();
    renameWatchlistUseCase = RenameWatchlistUseCase(mockWatchlistRepository);
  });

  test('renames the watchlist with the trimmed name', () async {
    // Arrange
    when(() => mockWatchlistRepository.renameWatchlist('tech', 'IT Services'))
        .thenAnswer((_) async {});

    // Act
    await renameWatchlistUseCase(watchlistId: 'tech', name: '  IT Services ');

    // Assert
    verify(() => mockWatchlistRepository.renameWatchlist('tech', 'IT Services'))
        .called(1);
    verifyNoMoreInteractions(mockWatchlistRepository);
  });

  test('rejects an empty or whitespace-only name without calling the '
      'repository', () async {
    await expectLater(
      renameWatchlistUseCase(watchlistId: 'tech', name: ''),
      throwsA(isA<WatchlistException>()),
    );
    await expectLater(
      renameWatchlistUseCase(watchlistId: 'tech', name: '  '),
      throwsA(isA<WatchlistException>()),
    );
    verifyNever(() => mockWatchlistRepository.renameWatchlist(any(), any()));
  });

  test('rethrows errors from the repository, e.g. an unknown id', () async {
    when(() => mockWatchlistRepository.renameWatchlist('missing', 'IT'))
        .thenThrow(const WatchlistException('Watchlist not found'));

    await expectLater(
      renameWatchlistUseCase(watchlistId: 'missing', name: 'IT'),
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
