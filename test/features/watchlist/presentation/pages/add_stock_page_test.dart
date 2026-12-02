import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradingtask/app/router/app_router.dart';
import 'package:tradingtask/app/router/route_paths.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';
import 'package:tradingtask/features/market/presentation/widgets/stock_list_tile.dart';
import 'package:tradingtask/features/watchlist/domain/entities/watchlist.dart';
import 'package:tradingtask/features/watchlist/domain/repositories/watchlist_repository.dart';
import 'package:tradingtask/features/watchlist/presentation/bloc/watchlist_bloc.dart';
import 'package:tradingtask/features/watchlist/presentation/pages/add_stock_page.dart';
import 'package:tradingtask/features/watchlist/presentation/pages/watchlist_page.dart';

import '../../../../helpers/test_data.dart';

// Widget test for the stock picker, using the real router, so the picker
// gets its WatchlistBloc exactly as in the app.
void main() {
  late MockMarketRepository mockMarketRepository;
  late Map<String, StreamController<Quote>> quoteControllers;

  setUp(() {
    mockMarketRepository = MockMarketRepository();
    quoteControllers = stubLiveQuotes(mockMarketRepository);
    sl.registerSingleton<MarketRepository>(mockMarketRepository);
    sl.registerSingleton<WatchlistRepository>(
      inMemoryWatchlistRepository(stored: [tTechWatchlist, tBanksWatchlist]),
    );
    registerWatchlistDependencies();
  });

  tearDown(() async {
    await sl.reset();
    for (final controller in quoteControllers.values) {
      await controller.close();
    }
  });

  Future<void> pumpAt(WidgetTester tester, String location) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    appRouter.go(location);
    await tester.pumpWidget(MaterialApp.router(routerConfig: appRouter));
    await tester.pumpAndSettle();
  }

  Finder pickerRow(String symbol) => find.widgetWithText(ListTile, symbol);

  bool isEnabled(WidgetTester tester, String symbol) =>
      tester.widget<ListTile>(pickerRow(symbol)).enabled;

  List<String> symbolsOf(WidgetTester tester, String watchlistId) {
    final bloc = BlocProvider.of<WatchlistBloc>(
      tester.element(find.byType(AddStockPage)),
    );
    return bloc.state.watchlists
        .firstWhere((Watchlist w) => w.id == watchlistId)
        .symbols;
  }

  testWidgets('lists every stock; stocks already added are marked and '
      'disabled', (tester) async {
    await pumpAt(tester, '/watchlist/add-stock/tech');

    expect(find.text('Add to Tech'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(10));
    // Tech holds TCS and INFY.
    expect(isEnabled(tester, 'TCS'), isFalse);
    expect(isEnabled(tester, 'INFY'), isFalse);
    expect(isEnabled(tester, 'LT'), isTrue);
    expect(
      find.descendant(
        of: pickerRow('TCS'),
        matching: find.byIcon(Icons.check_circle),
      ),
      findsOneWidget,
    );
  });

  testWidgets('adds to the watchlist in the route, not the selected one', (
    tester,
  ) async {
    // Tech is the selected watchlist; the picker is opened for Banks.
    await pumpAt(tester, '/watchlist/add-stock/banks');

    await tester.tap(pickerRow('LT'));
    await tester.pumpAndSettle();

    expect(symbolsOf(tester, 'banks'), ['SBIN', 'LT']);
    expect(symbolsOf(tester, 'tech'), ['TCS', 'INFY']);
    expect(isEnabled(tester, 'LT'), isFalse); // now marked as added
  });

  testWidgets('a stock cannot be added twice', (tester) async {
    await pumpAt(tester, '/watchlist/add-stock/banks');

    await tester.tap(pickerRow('SBIN')); // already in Banks: disabled
    await tester.tap(pickerRow('LT'));
    await tester.pumpAndSettle();
    await tester.tap(pickerRow('LT')); // just added: disabled now
    await tester.pumpAndSettle();

    expect(symbolsOf(tester, 'banks'), ['SBIN', 'LT']);
  });

  testWidgets('Add stock opens the picker for the selected watchlist, and '
      'the stock appears on return using the same bloc', (tester) async {
    await pumpAt(tester, RoutePaths.watchlist);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Banks'));
    await tester.pumpAndSettle();
    final pageBloc = BlocProvider.of<WatchlistBloc>(
      tester.element(find.byType(WatchlistPage)),
    );

    await tester.tap(find.text('Add stock'));
    await tester.pumpAndSettle();
    expect(find.text('Add to Banks'), findsOneWidget);
    final pickerBloc = BlocProvider.of<WatchlistBloc>(
      tester.element(find.byType(AddStockPage)),
    );
    expect(identical(pickerBloc, pageBloc), isTrue);

    await tester.tap(pickerRow('LT'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    final rows = tester.widgetList<StockListTile>(find.byType(StockListTile));
    expect([for (final row in rows) row.stock.symbol], ['SBIN', 'LT']);
  });

  testWidgets('an unknown watchlist id shows "Watchlist not found"', (
    tester,
  ) async {
    await pumpAt(tester, '/watchlist/add-stock/missing');

    expect(find.text('Watchlist not found'), findsOneWidget);
  });
}
