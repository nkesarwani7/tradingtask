import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradingtask/app/router/app_router.dart';
import 'package:tradingtask/app/router/route_paths.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';
import 'package:tradingtask/features/holdings/presentation/pages/holdings_page.dart';
import 'package:tradingtask/features/market/presentation/pages/market_page.dart';
import 'package:tradingtask/features/market/presentation/pages/stock_detail_page.dart';
import 'package:tradingtask/features/orders/presentation/pages/order_receipt_page.dart';
import 'package:tradingtask/features/orders/presentation/pages/orders_page.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/repositories/portfolio_repository.dart';
import 'package:tradingtask/features/trade/presentation/pages/trade_ticket_page.dart';
import 'package:tradingtask/features/watchlist/domain/repositories/watchlist_repository.dart';
import 'package:tradingtask/features/watchlist/presentation/pages/watchlist_page.dart';

import '../../helpers/test_data.dart';

// Widget test for the real router: the tabs, the receipt and the trade flow.
void main() {
  // appRouter is a single global object, so put it back on the first tab
  // before each test.
  // The tab pages read their dependencies from sl, so register them for
  // each test.
  setUp(() {
    appRouter.go(RoutePaths.market);
    sl.registerSingleton<MarketRepository>(MarketRepositoryImpl());
    sl.registerSingleton<WatchlistRepository>(inMemoryWatchlistRepository());
    registerWatchlistDependencies();
    // One saved order (o1), so the Orders tab and the receipt have data.
    sl.registerSingleton<PortfolioRepository>(
      inMemoryPortfolioRepository(
        storedRecord: {
          // After buying 2 TCS @ ₹3,855.75 from ₹10,00,000.
          'cashPaise': 100000000 - 771150,
          'holdings': [
            {'symbol': 'TCS', 'quantity': 2, 'totalInvestedPaise': 771150},
          ],
          'orders': [
            {
              'id': 'o1',
              'symbol': 'TCS',
              'side': 'buy',
              'quantity': 2,
              'pricePaise': 385575,
              'executedAtMicros': tOrderTime.microsecondsSinceEpoch,
            },
          ],
        },
      ),
    );
    registerTradingDependencies();
  });

  tearDown(() => sl.reset());

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: appRouter));
    await tester.pumpAndSettle();
  }

  int selectedTab(WidgetTester tester) =>
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('starts on Market, and tapping a tab shows its page', (
    tester,
  ) async {
    await pumpApp(tester);

    for (final label in ['Market', 'Watchlist', 'Holdings', 'Orders']) {
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
    expect(find.byType(MarketPage), findsOneWidget);
    expect(selectedTab(tester), 0);

    await tapTab(tester, 'Watchlist');
    expect(find.byType(WatchlistPage), findsOneWidget);
    expect(selectedTab(tester), 1);

    await tapTab(tester, 'Holdings');
    expect(find.byType(HoldingsPage), findsOneWidget);
    expect(selectedTab(tester), 2);

    await tapTab(tester, 'Orders');
    expect(find.byType(OrdersPage), findsOneWidget);
    expect(selectedTab(tester), 3);

    await tapTab(tester, 'Market');
    expect(find.byType(MarketPage), findsOneWidget);
    expect(selectedTab(tester), 0);
  });

  testWidgets('Orders tab → tap an order → receipt → Done returns to Orders', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapTab(tester, 'Orders');

    await tester.tap(find.text('BUY  TCS'));
    await tester.pumpAndSettle();

    expect(find.byType(OrderReceiptPage), findsOneWidget);
    expect(find.text('Order executed'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();

    expect(find.byType(OrdersPage), findsOneWidget);
    expect(selectedTab(tester), 3);
  });

  group('trade ticket route', () {
    TradeTicketPage ticketPage(WidgetTester tester) =>
        tester.widget<TradeTicketPage>(find.byType(TradeTicketPage));

    testWidgets('/stock/:symbol/trade opens the ticket full screen with the '
        'side from the query, Buy by default', (tester) async {
      await pumpApp(tester);

      appRouter.push('/stock/TCS/trade?side=sell');
      await tester.pumpAndSettle();

      expect(ticketPage(tester).symbol, 'TCS');
      expect(ticketPage(tester).initialSide, OrderSide.sell);
      expect(find.byType(NavigationBar), findsNothing);

      appRouter.push('/stock/TCS/trade'); // no side: Buy
      await tester.pumpAndSettle();

      expect(ticketPage(tester).initialSide, OrderSide.buy);
    });

    testWidgets('Stock Detail → Buy → ticket → order → receipt → Done '
        'returns to Stock Detail', (tester) async {
      await pumpApp(tester);
      appRouter.push('/stock/TCS');
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Buy'));
      await tester.pumpAndSettle();
      expect(find.byType(TradeTicketPage), findsOneWidget);

      await tester.enterText(find.byType(TextField), '1');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Submit Order'));
      await tester.pumpAndSettle();

      expect(find.byType(OrderReceiptPage), findsOneWidget);
      expect(find.text('Order executed'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Done'));
      await tester.pumpAndSettle();

      expect(find.byType(StockDetailPage), findsOneWidget);
      expect(find.byType(TradeTicketPage), findsNothing);
    });
  });
}
