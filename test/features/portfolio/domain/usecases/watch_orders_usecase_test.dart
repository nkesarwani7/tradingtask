import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/portfolio/domain/entities/portfolio.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/watch_orders_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with a mock: WatchOrdersUseCase turns the repository's portfolio
// stream into a stream of orders.
void main() {
  late MockPortfolioRepository mockPortfolioRepository;
  late WatchOrdersUseCase watchOrdersUseCase;

  setUp(() {
    mockPortfolioRepository = MockPortfolioRepository();
    watchOrdersUseCase = WatchOrdersUseCase(mockPortfolioRepository);
  });

  test('emits the orders of every portfolio, newest first', () {
    when(() => mockPortfolioRepository.watchPortfolio()).thenAnswer(
      (_) => Stream.fromIterable([Portfolio.initial(), tPortfolioWithOrders]),
    );

    expect(
      watchOrdersUseCase(),
      emitsInOrder([
        isEmpty,
        [tInfyBuyOrder, tTcsBuyOrder],
        emitsDone,
      ]),
    );
  });
}
