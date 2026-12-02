import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';
import 'package:tradingtask/features/market/presentation/pages/stock_detail_page.dart';

import '../../../../helpers/test_data.dart';

void main() {
  late MarketRepositoryImpl marketRepository;

  // StockDetailPage calls sl<MarketRepository>().
  setUp(() {
    marketRepository = MarketRepositoryImpl(random: FixedRandom(alwaysUp));
    sl.registerSingleton<MarketRepository>(marketRepository);
  });

  tearDown(() => sl.reset());

  Future<void> pumpDetailPage(WidgetTester tester, String symbol) {
    return tester.pumpWidget(
      MaterialApp(home: StockDetailPage(symbol: symbol)),
    );
  }

  testWidgets('shows name, live price, change and previous close', (
    tester,
  ) async {
    await pumpDetailPage(tester, 'RELIANCE');

    expect(find.text('RELIANCE'), findsOneWidget); // app bar
    expect(find.text('Reliance Industries'), findsOneWidget);
    expect(find.text('Previous close'), findsOneWidget);
    // Price and previous close are equal before any update.
    expect(find.text('₹2,950.40'), findsNWidgets(2));
    expect(find.text('₹0.00 (0.00%)'), findsOneWidget);
  });

  testWidgets('the price updates live; previous close stays the same', (
    tester,
  ) async {
    await pumpDetailPage(tester, 'RELIANCE');

    marketRepository.start();
    await runSlots(tester, marketRepository, 1); // RELIANCE's slot
    marketRepository.pause();

    expect(find.text('₹2,950.50'), findsOneWidget); // live price
    expect(find.text('₹2,950.40'), findsOneWidget); // previous close
    // ₹0.10 on ₹2,950.40 is 0.003%, shown as 0.00% (whole basis points).
    expect(find.text('+₹0.10 (0.00%)'), findsOneWidget);
  });

  testWidgets('an unknown symbol shows "Stock not found"', (tester) async {
    await pumpDetailPage(tester, 'ZZZ');

    expect(find.text('Stock not found'), findsOneWidget);
  });
}
