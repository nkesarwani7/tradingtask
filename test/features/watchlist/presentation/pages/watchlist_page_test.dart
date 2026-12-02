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
import 'package:tradingtask/features/watchlist/presentation/pages/watchlist_page.dart';

import '../../../../helpers/test_data.dart';

// Widget test: the real router, WatchlistBloc and WatchlistRepositoryImpl
// (on a mocked Hive box), with a mocked MarketRepository whose per-stock
// streams the test controls.
void main() {
  late MockMarketRepository mockMarketRepository;
  late Map<String, StreamController<Quote>> quoteControllers;

  setUp(() {
    mockMarketRepository = MockMarketRepository();
    quoteControllers = stubLiveQuotes(mockMarketRepository);
    sl.registerSingleton<MarketRepository>(mockMarketRepository);
    registerWatchlistDependencies();
  });

  tearDown(() async {
    await sl.reset();
    for (final controller in quoteControllers.values) {
      await controller.close();
    }
  });

  /// [stored]: null = first launch, [] = every watchlist deleted.
  Future<void> pumpWatchlistPage(
    WidgetTester tester, {
    List<Watchlist>? stored,
  }) async {
    sl.registerSingleton<WatchlistRepository>(
      inMemoryWatchlistRepository(stored: stored),
    );
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    appRouter.go(RoutePaths.watchlist);
    await tester.pumpWidget(MaterialApp.router(routerConfig: appRouter));
    await tester.pumpAndSettle();
  }

  WatchlistBloc blocOf(WidgetTester tester) => BlocProvider.of<WatchlistBloc>(
    tester.element(find.byType(WatchlistPage)),
  );

  /// Symbols of the visible stock rows, top to bottom.
  List<String> visibleSymbols(WidgetTester tester) => [
    for (final tile in tester.widgetList<StockListTile>(
      find.byType(StockListTile),
    ))
      tile.stock.symbol,
  ];

  /// A pushed quote reaches its row in a microtask during the first frame,
  /// which marks the row for rebuild; the second frame draws it.
  Future<void> deliverQuote(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  bool isChipSelected(WidgetTester tester, String name) =>
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, name)).selected;

  Future<void> openMenuItem(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('Watchlist options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  group('no watchlists', () {
    testWidgets('shows the empty state; creating a watchlist selects it', (
      tester,
    ) async {
      await pumpWatchlistPage(tester, stored: []);

      expect(find.text('No watchlists yet'), findsOneWidget);
      expect(find.text('Add stock'), findsNothing); // nothing to add to

      await tester.tap(find.text('Create Watchlist'));
      await tester.pumpAndSettle();
      // The Create button stays disabled until a name is typed.
      final createButton = find.widgetWithText(FilledButton, 'Create');
      expect(tester.widget<FilledButton>(createButton).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'Tech');
      await tester.pump();
      await tester.tap(createButton);
      await tester.pumpAndSettle();

      expect(find.text('No watchlists yet'), findsNothing);
      expect(isChipSelected(tester, 'Tech'), isTrue);
      expect(find.text('No stocks in this watchlist'), findsOneWidget);
    });
  });

  group('watchlists', () {
    testWidgets('first launch shows the default watchlist with live prices', (
      tester,
    ) async {
      await pumpWatchlistPage(tester);

      expect(isChipSelected(tester, 'My Watchlist'), isTrue);
      expect(visibleSymbols(tester), [
        'RELIANCE',
        'TCS',
        'INFY',
        'HDFCBANK',
        'ICICIBANK',
      ]);
      expect(find.text('₹2,950.40'), findsOneWidget); // RELIANCE price
    });

    testWidgets('tapping a chip switches to that watchlist', (tester) async {
      await pumpWatchlistPage(
        tester,
        stored: [tTechWatchlist, tBanksWatchlist],
      );
      expect(visibleSymbols(tester), ['TCS', 'INFY']);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Banks'));
      await tester.pumpAndSettle();

      expect(isChipSelected(tester, 'Banks'), isTrue);
      expect(isChipSelected(tester, 'Tech'), isFalse);
      expect(visibleSymbols(tester), ['SBIN']);
    });

    testWidgets('a new watchlist is created and selected', (tester) async {
      await pumpWatchlistPage(tester, stored: [tTechWatchlist]);

      await tester.tap(find.byTooltip('New watchlist'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Energy');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Create'));
      await tester.pumpAndSettle();

      expect(isChipSelected(tester, 'Energy'), isTrue);
      expect(isChipSelected(tester, 'Tech'), isFalse);
    });

    testWidgets('rename changes the selected watchlist\'s name', (
      tester,
    ) async {
      await pumpWatchlistPage(tester, stored: [tTechWatchlist]);

      await openMenuItem(tester, 'Rename');
      // The dialog starts with the current name.
      expect(find.widgetWithText(TextField, 'Tech'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'IT Services');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ChoiceChip, 'IT Services'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Tech'), findsNothing);
      expect(visibleSymbols(tester), ['TCS', 'INFY']);
    });

    testWidgets('delete removes the watchlist and selects another one', (
      tester,
    ) async {
      await pumpWatchlistPage(
        tester,
        stored: [tTechWatchlist, tBanksWatchlist],
      );

      await openMenuItem(tester, 'Delete');
      expect(find.text('Delete "Tech"?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ChoiceChip, 'Tech'), findsNothing);
      expect(isChipSelected(tester, 'Banks'), isTrue);
      expect(visibleSymbols(tester), ['SBIN']);
    });

    testWidgets('cancelling delete keeps the watchlist', (tester) async {
      await pumpWatchlistPage(tester, stored: [tTechWatchlist]);

      await openMenuItem(tester, 'Delete');
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      expect(isChipSelected(tester, 'Tech'), isTrue);
    });

    testWidgets('deleting the last watchlist shows the empty state', (
      tester,
    ) async {
      await pumpWatchlistPage(tester, stored: [tTechWatchlist]);

      await openMenuItem(tester, 'Delete');
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('No watchlists yet'), findsOneWidget);
      expect(find.text('Create Watchlist'), findsOneWidget);
      expect(blocOf(tester).state.watchlists, isEmpty);
      expect(blocOf(tester).state.selectedWatchlistId, isNull);
    });
  });

  group('stocks', () {
    testWidgets('removing a stock removes its row and price subscription', (
      tester,
    ) async {
      await pumpWatchlistPage(tester, stored: [tTechWatchlist]);
      expect(quoteControllers['TCS']!.hasListener, isTrue);

      await tester.tap(find.byTooltip('Remove TCS'));
      await tester.pumpAndSettle();

      expect(visibleSymbols(tester), ['INFY']);
      expect(quoteControllers['TCS']!.hasListener, isFalse);
      expect(quoteControllers['INFY']!.hasListener, isTrue);
    });

    testWidgets('removing the last stock shows the empty-watchlist message', (
      tester,
    ) async {
      await pumpWatchlistPage(tester, stored: [tBanksWatchlist]);

      await tester.tap(find.byTooltip('Remove SBIN'));
      await tester.pumpAndSettle();

      expect(find.text('No stocks in this watchlist'), findsOneWidget);
    });

    group('reordering by dragging', () {
      final fourStocks = Watchlist(
        id: 'four',
        name: 'Four',
        symbols: ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK'],
      );

      /// Drags [symbol]'s handle by [rows] row heights (negative = up).
      Future<void> dragRow(
        WidgetTester tester,
        String symbol,
        double rows,
      ) async {
        final handle = find.descendant(
          of: find.widgetWithText(StockListTile, symbol),
          matching: find.byIcon(Icons.drag_handle),
        );
        final rowHeight = tester
            .getSize(find.byType(StockListTile).first)
            .height;
        final gesture = await tester.startGesture(tester.getCenter(handle));
        await tester.pump();
        for (var step = 0; step < 10; step++) {
          await gesture.moveBy(Offset(0, rowHeight * rows / 10));
          await tester.pump();
        }
        await gesture.up();
        await tester.pumpAndSettle();
      }

      testWidgets('moving a stock down lands it at the right position', (
        tester,
      ) async {
        await pumpWatchlistPage(tester, stored: [fourStocks]);

        // RELIANCE from position 0 down by two rows: final position 2.
        await dragRow(tester, 'RELIANCE', 2);

        expect(visibleSymbols(tester), ['TCS', 'INFY', 'RELIANCE', 'HDFCBANK']);
        expect(blocOf(tester).state.selectedWatchlist!.symbols, [
          'TCS',
          'INFY',
          'RELIANCE',
          'HDFCBANK',
        ]);
      });

      testWidgets('moving a stock up lands it at the right position', (
        tester,
      ) async {
        await pumpWatchlistPage(tester, stored: [fourStocks]);

        // HDFCBANK from position 3 up by two rows: final position 1.
        await dragRow(tester, 'HDFCBANK', -2);

        expect(visibleSymbols(tester), ['RELIANCE', 'HDFCBANK', 'TCS', 'INFY']);
      });

      testWidgets('after reordering, each row still shows its own price', (
        tester,
      ) async {
        await pumpWatchlistPage(tester, stored: [fourStocks]);
        await dragRow(tester, 'RELIANCE', 2);

        quoteControllers['RELIANCE']!.add(
          const Quote(
            symbol: 'RELIANCE',
            pricePaise: 300000,
            previousClosePaise: 295040,
          ),
        );
        await deliverQuote(tester);

        final relianceRow = find.widgetWithText(StockListTile, 'RELIANCE');
        expect(
          find.descendant(of: relianceRow, matching: find.text('₹3,000.00')),
          findsOneWidget,
        );
      });
    });
  });

  group('live prices', () {
    testWidgets('a price change updates that row without a bloc emission', (
      tester,
    ) async {
      await pumpWatchlistPage(tester, stored: [tTechWatchlist]);
      // A bloc emits by replacing its state object. If the state is the very
      // same object afterwards, the bloc emitted nothing.
      // (Listening to bloc.stream inside testWidgets keeps the test from
      // finishing, so the state object is compared instead.)
      final stateBefore = blocOf(tester).state;

      quoteControllers['TCS']!.add(
        const Quote(
          symbol: 'TCS',
          pricePaise: 386575,
          previousClosePaise: 385575,
        ),
      );
      await deliverQuote(tester);

      expect(find.text('₹3,865.75'), findsOneWidget); // TCS: +₹10.00
      expect(find.text('+₹10.00 (+0.25%)'), findsOneWidget);
      expect(find.text('₹1,554.10'), findsOneWidget); // INFY unchanged
      // The bloc never saw the price change.
      expect(identical(blocOf(tester).state, stateBefore), isTrue);
    });
  });
}
