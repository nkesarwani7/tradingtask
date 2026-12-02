import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/get_order_by_id_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with a mock: GetOrderByIdUseCase looks the order up in the
// repository's current portfolio.
void main() {
  late MockPortfolioRepository mockPortfolioRepository;
  late GetOrderByIdUseCase getOrderByIdUseCase;

  setUp(() {
    mockPortfolioRepository = MockPortfolioRepository();
    getOrderByIdUseCase = GetOrderByIdUseCase(mockPortfolioRepository);
    when(() => mockPortfolioRepository.portfolio)
        .thenReturn(tPortfolioWithOrders);
  });

  test('returns the order with the given id, or null if there is none', () {
    expect(getOrderByIdUseCase(orderId: 'o1'), tTcsBuyOrder);
    expect(getOrderByIdUseCase(orderId: 'missing'), isNull);
  });
}
