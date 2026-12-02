import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradingtask/app/router/app_router.dart';
import 'package:tradingtask/app/router/route_paths.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';
import 'package:tradingtask/features/holdings/presentation/pages/holdings_page.dart';
import 'package:tradingtask/features/market/presentation/pages/market_page.dart';
import 'package:tradingtask/features/orders/presentation/pages/orders_page.dart';
import 'package:tradingtask/features/watchlist/domain/repositories/watchlist_repository.dart';
import 'package:tradingtask/features/watchlist/presentation/pages/watchlist_page.dart';

import '../../helpers/test_data.dart';

// Widget test for the real router: four tabs, starting on Market, and
// tapping a tab shows its page.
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
  });

  tearDown(() => sl.reset());

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: appRouter));
    await tester.pumpAndSettle();
  }

  int selectedTab(WidgetTester tester) =>
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

  testWidgets('shows four tabs and starts on Market', (tester) async {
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
  });

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('tapping a tab shows its page', (tester) async {
    await pumpApp(tester);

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
}
