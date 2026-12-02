import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/watchlist/domain/entities/watchlist.dart';
import 'package:tradingtask/features/watchlist/domain/exceptions/watchlist_exception.dart';
import 'package:tradingtask/features/watchlist/domain/usecases/create_watchlist_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with a mock: CreateWatchlistUseCase depends on
// WatchlistRepository, so we give it a mock and control what it returns.
void main() {
  late MockWatchlistRepository mockWatchlistRepository;
  late CreateWatchlistUseCase createWatchlistUseCase;

  final banks = Watchlist(id: 'banks', name: 'Banks', symbols: const []);

  setUp(() {
    mockWatchlistRepository = MockWatchlistRepository();
    createWatchlistUseCase = CreateWatchlistUseCase(mockWatchlistRepository);
  });

  test('creates the watchlist and returns it', () async {
    // Arrange
    when(() => mockWatchlistRepository.createWatchlist('Banks'))
        .thenAnswer((_) async => banks);

    // Act
    final result = await createWatchlistUseCase(name: 'Banks');

    // Assert
    expect(result, banks);
    verify(() => mockWatchlistRepository.createWatchlist('Banks')).called(1);
    verifyNoMoreInteractions(mockWatchlistRepository);
  });

  test('passes the trimmed name to the repository', () async {
    when(() => mockWatchlistRepository.createWatchlist('Banks'))
        .thenAnswer((_) async => banks);

    await createWatchlistUseCase(name: '  Banks  ');

    verify(() => mockWatchlistRepository.createWatchlist('Banks')).called(1);
  });

  test('rejects an empty or whitespace-only name without calling the '
      'repository', () async {
    await expectLater(
      createWatchlistUseCase(name: ''),
      throwsA(isA<WatchlistException>()),
    );
    await expectLater(
      createWatchlistUseCase(name: '   '),
      throwsA(isA<WatchlistException>()),
    );
    verifyNever(() => mockWatchlistRepository.createWatchlist(any()));
  });

  test('rethrows errors from the repository', () async {
    when(() => mockWatchlistRepository.createWatchlist('Banks'))
        .thenThrow(Exception('disk full'));

    expect(
      () => createWatchlistUseCase(name: 'Banks'),
      throwsA(isA<Exception>()),
    );
  });
}
