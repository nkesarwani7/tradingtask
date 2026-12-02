import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/get_portfolio_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with a mock: GetPortfolioUseCase depends on PortfolioRepository,
// so we give it a MockPortfolioRepository and control what it returns.
void main() {
  late MockPortfolioRepository mockPortfolioRepository;
  late GetPortfolioUseCase getPortfolioUseCase;

  setUp(() {
    mockPortfolioRepository = MockPortfolioRepository();
    getPortfolioUseCase = GetPortfolioUseCase(mockPortfolioRepository);
  });

  test('returns the current portfolio from the repository', () {
    when(() => mockPortfolioRepository.portfolio)
        .thenReturn(tPortfolioWithOrders);

    final result = getPortfolioUseCase();

    expect(result, tPortfolioWithOrders);
    verify(() => mockPortfolioRepository.portfolio).called(1);
    verifyNoMoreInteractions(mockPortfolioRepository);
  });
}
