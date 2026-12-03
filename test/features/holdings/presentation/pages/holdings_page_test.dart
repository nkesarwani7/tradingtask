import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/app/router/route_names.dart';
import 'package:tradingtask/app/router/route_paths.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/holdings/presentation/pages/holdings_page.dart';
import 'package:tradingtask/features/holdings/presentation/widgets/holdings_summary.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';
import 'package:tradingtask/features/portfolio/domain/repositories/portfolio_repository.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/sort_holdings_usecase.dart';

import '../../../../helpers/test_data.dart';

// Widget test: renders HoldingsPage inside a small GoRouter, with the real
// HoldingsBloc, use cases and portfolio repository (on a mocked Hive box),
// and a mocked market whose live quotes the test pushes by hand.
void main() {
  late MockMarketRepository mockMarketRepository;
  late Map<String, StreamController<Quote>> quoteControllers;

  // Prices start at the previous close: TCS ₹3,855.75, INFY ₹1,554.10.
  //   TCS:  2 shares, cost ₹7,000.00  → worth ₹7,711.50,  +₹711.50 (+10.16%)
  //   INFY: 10 shares, cost ₹15,000.00 → worth ₹15,541.00, +₹541.00 (+3.60%)
  //   Total: cost ₹22,000.00 → worth ₹23,252.50, +₹1,252.50 (+5.69%)
  const twoHoldings = {
    'cashPaise': 100000000 - 2200000,
    'holdings': [
      {'symbol': 'TCS', 'quantity': 2, 'totalInvestedPaise': 700000},
      {'symbol': 'INFY', 'quantity': 10, 'totalInvestedPaise': 1500000},
    ],
    'orders': [],
  };

  setUp(() {
    mockMarketRepository = MockMarketRepository();
    quoteControllers = stubLiveQuotes(mockMarketRepository);
    sl.registerSingleton<MarketRepository>(mockMarketRepository);
  });

  tearDown(() async {
    await sl.reset();
    for (final controller in quoteControllers.values) {
      await controller.close();
    }
  });

  /// The Holdings page for a portfolio saved as [storedRecord] (null: a new
  /// user with no holdings), with a stand-in Stock Detail route.
  Future<void> pumpHoldingsPage(
    WidgetTester tester, {
    Object? storedRecord,
  }) async {
    sl.registerSingleton<PortfolioRepository>(
      inMemoryPortfolioRepository(storedRecord: storedRecord),
    );
    registerTradingDependencies();
    final router = GoRouter(
      initialLocation: RoutePaths.holdings,
      routes: [
        GoRoute(
          path: RoutePaths.holdings,
          name: RouteNames.holdings,
          builder: (_, _) => const HoldingsPage(),
        ),
        GoRoute(
          path: RoutePaths.stockDetail,
          name: RouteNames.stockDetail,
          builder: (_, state) =>
              Scaffold(body: Text('Stock ${state.pathParameters['symbol']}')),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  Finder inRow(String symbol, String text) => find.descendant(
    of: find.widgetWithText(ListTile, symbol),
    matching: find.text(text),
  );

  Finder inSummary(String text) => find.descendant(
    of: find.byType(HoldingsSummary),
    matching: find.text(text),
  );

  bool isAbove(WidgetTester tester, String upper, String lower) =>
      tester.getTopLeft(find.text(upper)).dy <
      tester.getTopLeft(find.text(lower)).dy;

  testWidgets('with no holdings, shows "No holdings yet"', (tester) async {
    await pumpHoldingsPage(tester);

    expect(find.text('No holdings yet'), findsOneWidget);
    expect(find.byType(HoldingsSummary), findsNothing);
    expect(find.byTooltip('Sort'), findsNothing);
  });

  testWidgets('shows each holding\'s details and the portfolio summary', (
    tester,
  ) async {
    await pumpHoldingsPage(tester, storedRecord: twoHoldings);

    // Name, quantity, average price, value, P&L and LTP for each holding.
    expect(
      inRow('TCS', 'Tata Consultancy Services\nQty 2 · Avg ₹3,500.00'),
      findsOneWidget,
    );
    expect(inRow('TCS', '₹7,711.50'), findsOneWidget);
    expect(inRow('TCS', '+₹711.50 (+10.16%)'), findsOneWidget);
    expect(inRow('TCS', 'LTP ₹3,855.75'), findsOneWidget);
    expect(inRow('INFY', 'Infosys\nQty 10 · Avg ₹1,500.00'), findsOneWidget);
    expect(inRow('INFY', '₹15,541.00'), findsOneWidget);
    expect(inRow('INFY', '+₹541.00 (+3.60%)'), findsOneWidget);
    expect(inRow('INFY', 'LTP ₹1,554.10'), findsOneWidget);

    // Totals of both holdings.
    expect(inSummary('₹22,000.00'), findsOneWidget);
    expect(inSummary('₹23,252.50'), findsOneWidget);
    expect(inSummary('+₹1,252.50 (+5.69%)'), findsOneWidget);
  });

  testWidgets('a live price change updates that row and the summary', (
    tester,
  ) async {
    await pumpHoldingsPage(tester, storedRecord: twoHoldings);

    // INFY rises to ₹1,600.00. quoteOf is re-stubbed too, because the real
    // repository also returns the latest price from quoteOf.
    const newQuote = Quote(
      symbol: 'INFY',
      pricePaise: 160000,
      previousClosePaise: 155410,
    );
    when(() => mockMarketRepository.quoteOf('INFY')).thenReturn(newQuote);
    quoteControllers['INFY']!.add(newQuote);
    // One pump delivers the stream event, the next rebuilds.
    await tester.pump();
    await tester.pump();

    // INFY: worth ₹16,000.00, +₹1,000.00 (+6.66%).
    expect(inRow('INFY', 'LTP ₹1,600.00'), findsOneWidget);
    expect(inRow('INFY', '₹16,000.00'), findsOneWidget);
    expect(inRow('INFY', '+₹1,000.00 (+6.66%)'), findsOneWidget);
    // TCS is unchanged.
    expect(inRow('TCS', '₹7,711.50'), findsOneWidget);
    // Total: worth ₹23,711.50, +₹1,711.50 (+7.77%).
    expect(inSummary('₹22,000.00'), findsOneWidget);
    expect(inSummary('₹23,711.50'), findsOneWidget);
    expect(inSummary('+₹1,711.50 (+7.77%)'), findsOneWidget);
  });

  testWidgets('sorts by profit/loss by default, or by another sort from the '
      'menu', (tester) async {
    await pumpHoldingsPage(tester, storedRecord: twoHoldings);

    // Default: profit/loss, highest first. TCS (+₹711.50) is above INFY
    // (+₹541.00).
    expect(isAbove(tester, 'TCS', 'INFY'), isTrue);

    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    bool isChecked(String label) => tester
        .widget<CheckedPopupMenuItem<HoldingsSort>>(
          find.widgetWithText(CheckedPopupMenuItem<HoldingsSort>, label),
        )
        .checked;
    expect(isChecked('Profit/loss'), isTrue);
    expect(isChecked('Current value'), isFalse);
    expect(isChecked('Symbol'), isFalse);

    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<HoldingsSort>, 'Current value'),
    );
    await tester.pumpAndSettle();

    // INFY (₹15,541.00) now comes before TCS (₹7,711.50).
    expect(isAbove(tester, 'INFY', 'TCS'), isTrue);
    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    expect(isChecked('Current value'), isTrue);
  });

  testWidgets('sorted by profit/loss, a price change reorders the rows', (
    tester,
  ) async {
    await pumpHoldingsPage(tester, storedRecord: twoHoldings);
    expect(isAbove(tester, 'TCS', 'INFY'), isTrue);

    // INFY rises to ₹1,600.00: +₹1,000.00, now above TCS (+₹711.50).
    const newQuote = Quote(
      symbol: 'INFY',
      pricePaise: 160000,
      previousClosePaise: 155410,
    );
    when(() => mockMarketRepository.quoteOf('INFY')).thenReturn(newQuote);
    quoteControllers['INFY']!.add(newQuote);
    await tester.pumpAndSettle();

    expect(isAbove(tester, 'INFY', 'TCS'), isTrue);
  });

  testWidgets('tapping a holding opens its Stock Detail page', (tester) async {
    await pumpHoldingsPage(tester, storedRecord: twoHoldings);

    await tester.tap(find.text('INFY'));
    await tester.pumpAndSettle();

    expect(find.text('Stock INFY'), findsOneWidget);
  });
}
