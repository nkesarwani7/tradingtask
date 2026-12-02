import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradingtask/app/router/route_names.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/market/data/datasources/stock_catalog.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';
import 'package:tradingtask/features/market/presentation/pages/market_page.dart';
import 'package:tradingtask/features/market/presentation/pages/stock_detail_page.dart';
import 'package:tradingtask/features/market/presentation/widgets/stock_list_tile.dart';

import '../../../../helpers/test_data.dart';

// Widget test: MarketPage with the real market engine (prices always go up
// by ₹0.10 per slot), inside a small GoRouter so tapping a row can navigate.
void main() {
  late MarketRepositoryImpl marketRepository;

  // MarketPage and StockDetailPage call sl<MarketRepository>().
  setUp(() {
    marketRepository = MarketRepositoryImpl(random: FixedRandom(alwaysUp));
    sl.registerSingleton<MarketRepository>(marketRepository);
  });

  tearDown(() => sl.reset());

  Future<void> pumpMarketPage(WidgetTester tester) async {
    // A tall screen, so all ten rows are built without scrolling.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/market',
      routes: [
        GoRoute(
          path: '/market',
          name: RouteNames.market,
          builder: (_, _) => const MarketPage(),
        ),
        GoRoute(
          path: '/stock/:symbol',
          name: RouteNames.stockDetail,
          builder: (_, state) =>
              StockDetailPage(symbol: state.pathParameters['symbol']!),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  testWidgets('shows all ten stocks with symbol, name and price', (
    tester,
  ) async {
    await pumpMarketPage(tester);

    expect(find.byType(StockListTile), findsNWidgets(10));
    for (final stock in stockCatalog) {
      final row = find.byWidgetPredicate(
        (widget) => widget is StockListTile && widget.stock == stock,
      );
      expect(row, findsOneWidget);
      // findsWidgets, because ITC's company name is also "ITC".
      expect(
        find.descendant(of: row, matching: find.text(stock.symbol)),
        findsWidgets,
      );
      expect(
        find.descendant(of: row, matching: find.text(stock.name)),
        findsWidgets,
      );
    }
    expect(find.text('₹2,950.40'), findsOneWidget); // RELIANCE
    expect(find.text('₹3,855.75'), findsOneWidget); // TCS
    // No price has moved yet, so every row shows no change.
    expect(find.text('₹0.00 (0.00%)'), findsNWidgets(10));
  });

  testWidgets('a price update changes only that stock\'s row', (tester) async {
    await pumpMarketPage(tester);

    marketRepository.start();
    await runSlots(tester, marketRepository, 1); // the first slot is RELIANCE
    marketRepository.pause();

    expect(find.text('₹2,950.50'), findsOneWidget);
    // ₹0.10 on ₹2,950.40 is 0.003%, shown as 0.00% (whole basis points).
    expect(find.text('+₹0.10 (0.00%)'), findsOneWidget);
    expect(find.text('₹3,855.75'), findsOneWidget); // TCS unchanged
    expect(find.text('₹0.00 (0.00%)'), findsNWidgets(9));
  });

  testWidgets('tapping a stock opens its detail page', (tester) async {
    await pumpMarketPage(tester);

    await tester.tap(find.text('TCS'));
    await tester.pumpAndSettle();

    expect(find.byType(StockDetailPage), findsOneWidget);
    expect(find.text('Tata Consultancy Services'), findsOneWidget);
    expect(find.text('Previous close'), findsOneWidget);
  });
}
