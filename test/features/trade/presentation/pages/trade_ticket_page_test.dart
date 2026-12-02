import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/app/router/route_names.dart';
import 'package:tradingtask/app/router/route_paths.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/trade_exception.dart';
import 'package:tradingtask/features/trade/presentation/bloc/trade_ticket_bloc.dart';
import 'package:tradingtask/features/trade/presentation/pages/trade_ticket_page.dart';

import '../../../../helpers/test_data.dart';

// Widget test: renders TradeTicketPage inside a small GoRouter, types and
// taps like a user, and checks what is shown and where submit goes.
//
// TradeTicketPage calls sl<TradeTicketBloc>() and sl<MarketRepository>(), so
// we register a real TradeTicketBloc that uses mocked use cases, and a mocked
// market whose live prices the test pushes by hand.
void main() {
  late MockGetPortfolioUseCase mockGetPortfolioUseCase;
  late MockPlaceOrderUseCase mockPlaceOrderUseCase;
  late MockMarketRepository mockMarketRepository;
  late Map<String, StreamController<Quote>> liveQuotes;
  late GoRouter router;

  // tPortfolioWithOrders: ₹9,90,734.40 cash, 2 TCS owned. TCS starts at its
  // previous close, ₹3,855.75.
  const tcsPrice = 385575;

  setUpAll(() {
    registerFallbackValue(OrderSide.buy);
  });

  setUp(() {
    mockGetPortfolioUseCase = MockGetPortfolioUseCase();
    mockPlaceOrderUseCase = MockPlaceOrderUseCase();
    mockMarketRepository = MockMarketRepository();
    liveQuotes = stubLiveQuotes(mockMarketRepository);
    when(() => mockGetPortfolioUseCase.call()).thenReturn(tPortfolioWithOrders);

    sl.registerSingleton<MarketRepository>(mockMarketRepository);
    sl.registerFactory<TradeTicketBloc>(
      () => TradeTicketBloc(mockGetPortfolioUseCase, mockPlaceOrderUseCase),
    );
  });

  tearDown(() async {
    await sl.reset();
    for (final controller in liveQuotes.values) {
      await controller.close();
    }
  });

  /// Opens the ticket for TCS on top of a stand-in previous screen, the way
  /// Stock Detail does. The receipt route is a stand-in that shows its id.
  Future<void> openTicket(
    WidgetTester tester, {
    OrderSide side = OrderSide.buy,
  }) async {
    router = GoRouter(
      initialLocation: '/previous',
      routes: [
        GoRoute(
          path: '/previous',
          builder: (_, _) => const Scaffold(body: Text('Previous screen')),
        ),
        GoRoute(
          path: RoutePaths.tradeTicket,
          name: RouteNames.tradeTicket,
          builder: (_, state) => TradeTicketPage(
            symbol: state.pathParameters['symbol']!,
            initialSide: side,
          ),
        ),
        GoRoute(
          path: RoutePaths.orderReceipt,
          name: RouteNames.orderReceipt,
          builder: (_, state) => Scaffold(
            body: Text('Receipt ${state.pathParameters['orderId']}'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.pushNamed(RouteNames.tradeTicket, pathParameters: {'symbol': 'TCS'});
    await tester.pumpAndSettle();
  }

  /// Sends a new live TCS price, as the market feed does.
  Future<void> pushTcsPrice(WidgetTester tester, int pricePaise) async {
    liveQuotes['TCS']!.add(
      Quote(
        symbol: 'TCS',
        pricePaise: pricePaise,
        previousClosePaise: tcsPrice,
      ),
    );
    // Like deliverQuote in the watchlist page test: one pump delivers the
    // stream event, the next one rebuilds with it.
    await tester.pump();
    await tester.pump();
  }

  Future<void> enterQuantity(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
  }

  /// The value on the line with [label], e.g. Order value.
  Finder valueOf(String label, String value) => find.descendant(
    of: find.widgetWithText(ListTile, label),
    matching: find.text(value),
  );

  final submitButton = find.widgetWithText(FilledButton, 'Submit Order');

  bool isSubmitEnabled(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed != null;

  Set<OrderSide> selectedSide(WidgetTester tester) => tester
      .widget<SegmentedButton<OrderSide>>(
        find.byType(SegmentedButton<OrderSide>),
      )
      .selected;

  void stubPlaceOrder(Future<Order> Function(Invocation) answer) {
    when(
      () => mockPlaceOrderUseCase.call(
        symbol: any(named: 'symbol'),
        side: any(named: 'side'),
        quantity: any(named: 'quantity'),
      ),
    ).thenAnswer(answer);
  }

  group('ticket details', () {
    testWidgets('shows the stock, with the side from the route selected', (
      tester,
    ) async {
      await openTicket(tester, side: OrderSide.sell);

      expect(find.text('TCS'), findsOneWidget); // app bar
      expect(find.text('Tata Consultancy Services'), findsOneWidget);
      expect(find.text('Buy'), findsOneWidget);
      expect(find.text('Sell'), findsOneWidget);
      expect(selectedSide(tester), {OrderSide.sell});
    });

    testWidgets('Buy shows the available cash; Sell shows the shares owned', (
      tester,
    ) async {
      await openTicket(tester);
      expect(valueOf('Available cash', '₹9,90,734.40'), findsOneWidget);
      expect(find.text('Shares owned'), findsNothing);

      await tester.tap(find.text('Sell'));
      await tester.pumpAndSettle();

      expect(selectedSide(tester), {OrderSide.sell});
      expect(valueOf('Shares owned', '2'), findsOneWidget);
      expect(find.text('Available cash'), findsNothing);
    });
  });

  group('order value', () {
    testWidgets('is shown once a quantity is entered and follows it', (
      tester,
    ) async {
      await openTicket(tester);
      expect(valueOf('Order value', '—'), findsOneWidget);

      await enterQuantity(tester, '2');
      expect(valueOf('Order value', '₹7,711.50'), findsOneWidget); // 2 × price

      await enterQuantity(tester, '3');
      expect(valueOf('Order value', '₹11,567.25'), findsOneWidget);
    });

    testWidgets('a live price change updates the price and the order value', (
      tester,
    ) async {
      await openTicket(tester);
      await enterQuantity(tester, '2');
      expect(find.text('₹3,855.75'), findsOneWidget);

      await pushTcsPrice(tester, 390000);

      expect(find.text('₹3,900.00'), findsOneWidget);
      expect(valueOf('Order value', '₹7,800.00'), findsOneWidget);
    });
  });

  group('quantity input and validation', () {
    testWidgets('submit is disabled while the quantity is empty or invalid', (
      tester,
    ) async {
      await openTicket(tester);
      expect(isSubmitEnabled(tester), isFalse);
      expect(find.text('Enter a quantity'), findsNothing); // nothing typed yet

      await enterQuantity(tester, '0');

      expect(find.text('Quantity must be at least 1'), findsOneWidget);
      expect(isSubmitEnabled(tester), isFalse);
    });

    testWidgets('a buy that becomes too expensive when the price rises is '
        'disabled', (tester) async {
      await openTicket(tester);
      // ₹9,90,734.40 buys 256 TCS at ₹3,855.75 (₹9,87,072.00).
      await enterQuantity(tester, '256');
      expect(isSubmitEnabled(tester), isTrue);

      await pushTcsPrice(tester, 390000); // 256 × ₹3,900 = ₹9,98,400

      expect(find.text('Insufficient funds'), findsOneWidget);
      expect(isSubmitEnabled(tester), isFalse);
    });
  });

  group('submit', () {
    testWidgets('success replaces the ticket with the receipt for the '
        'executed order', (tester) async {
      final executed = Order(
        id: 'o42',
        symbol: 'TCS',
        side: OrderSide.sell,
        quantity: 1,
        pricePaise: tcsPrice,
        executedAt: tOrderTime,
      );
      stubPlaceOrder((_) async => executed);
      await openTicket(tester);
      await tester.tap(find.text('Sell'));
      await tester.pumpAndSettle();
      await enterQuantity(tester, '1');

      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('Receipt o42'), findsOneWidget);
      expect(find.byType(TradeTicketPage), findsNothing);
      verify(
        () => mockPlaceOrderUseCase.call(
          symbol: 'TCS',
          side: OrderSide.sell,
          quantity: 1,
        ),
      ).called(1);

      // The ticket was replaced, so going back skips it.
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Previous screen'), findsOneWidget);
    });

    testWidgets('a failed order shows the error and stays on the ticket', (
      tester,
    ) async {
      stubPlaceOrder(
        (_) async =>
            throw const TradeException('Another order is being placed'),
      );
      await openTicket(tester);
      await enterQuantity(tester, '1');

      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('Another order is being placed'), findsOneWidget);
      expect(find.byType(TradeTicketPage), findsOneWidget);
      expect(find.text('1'), findsOneWidget); // the quantity is kept
      expect(isSubmitEnabled(tester), isTrue); // the user can try again
    });
  });
}
