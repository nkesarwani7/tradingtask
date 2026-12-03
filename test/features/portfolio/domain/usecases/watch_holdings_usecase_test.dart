import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/portfolio/domain/entities/portfolio.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/watch_holdings_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with a mock: WatchHoldingsUseCase turns the repository's
// portfolio stream into a stream of holdings.
void main() {
  late MockPortfolioRepository mockPortfolioRepository;
  late WatchHoldingsUseCase watchHoldingsUseCase;

  setUp(() {
    mockPortfolioRepository = MockPortfolioRepository();
    watchHoldingsUseCase = WatchHoldingsUseCase(mockPortfolioRepository);
  });

  test('emits the holdings of every portfolio', () {
    when(() => mockPortfolioRepository.watchPortfolio()).thenAnswer(
      (_) => Stream.fromIterable([Portfolio.initial(), tPortfolioWithOrders]),
    );

    expect(
      watchHoldingsUseCase(),
      emitsInOrder([isEmpty, tPortfolioWithOrders.holdings, emitsDone]),
    );
  });
}
