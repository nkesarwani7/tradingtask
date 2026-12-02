import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/app/router/route_names.dart';
import 'package:tradingtask/app/router/route_paths.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/orders/presentation/bloc/order_receipt_bloc.dart';
import 'package:tradingtask/features/orders/presentation/pages/order_receipt_page.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/portfolio_storage_exception.dart';

import '../../../../helpers/test_data.dart';

// Widget test: renders OrderReceiptPage inside a small GoRouter, then checks
// what is shown and where Done goes.
void main() {
  late MockGetOrderByIdUseCase mockGetOrderByIdUseCase;
  late GoRouter router;

  // OrderReceiptPage calls sl<OrderReceiptBloc>(), so we register a real
  // OrderReceiptBloc that uses a mocked GetOrderByIdUseCase.
  setUp(() {
    mockGetOrderByIdUseCase = MockGetOrderByIdUseCase();
    sl.registerFactory<OrderReceiptBloc>(
      () => OrderReceiptBloc(mockGetOrderByIdUseCase),
    );
  });

  tearDown(() => sl.reset());

  /// A router with a stand-in previous screen and the receipt route.
  Future<void> pumpRouter(WidgetTester tester) async {
    router = GoRouter(
      initialLocation: '/previous',
      routes: [
        GoRoute(
          path: '/previous',
          builder: (_, _) => const Scaffold(body: Text('Previous screen')),
        ),
        GoRoute(
          path: RoutePaths.orderReceipt,
          name: RouteNames.orderReceipt,
          builder: (_, state) =>
              OrderReceiptPage(orderId: state.pathParameters['orderId']!),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  }

  /// Opens the receipt for [orderId] on top of the previous screen, the way
  /// the trade ticket does.
  Future<void> openReceiptFromPreviousScreen(
    WidgetTester tester,
    String orderId,
  ) async {
    await pumpRouter(tester);
    await tester.pumpAndSettle();
    router.pushNamed(
      RouteNames.orderReceipt,
      pathParameters: {'orderId': orderId},
    );
    await tester.pumpAndSettle();
  }

  void stubOrder(String orderId, Order? order) {
    when(() => mockGetOrderByIdUseCase.call(orderId: orderId))
        .thenReturn(order);
  }

  /// The value shown on the receipt line with [label].
  Finder valueOf(String label, String value) => find.descendant(
    of: find.widgetWithText(ListTile, label),
    matching: find.text(value),
  );

  testWidgets('a buy receipt shows every detail of the order', (tester) async {
    // tTcsBuyOrder: buy 2 TCS @ ₹3,855.75 on 2 Dec 2026, 10:30.
    stubOrder('o1', tTcsBuyOrder);

    await openReceiptFromPreviousScreen(tester, 'o1');

    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('Order executed'), findsOneWidget);
    expect(valueOf('Order type', 'Buy'), findsOneWidget);
    expect(valueOf('Stock', 'TCS'), findsOneWidget);
    expect(valueOf('Quantity', '2'), findsOneWidget);
    expect(valueOf('Price per share', '₹3,855.75'), findsOneWidget);
    expect(valueOf('Total value', '₹7,711.50'), findsOneWidget); // 2 × price
    expect(valueOf('Executed at', 'Dec 2, 2026, 10:30 AM'), findsOneWidget);
    verify(() => mockGetOrderByIdUseCase.call(orderId: 'o1')).called(1);
  });

  testWidgets('an unknown order shows "could not be found"', (tester) async {
    stubOrder('missing', null);

    await openReceiptFromPreviousScreen(tester, 'missing');

    expect(find.text('This order could not be found.'), findsOneWidget);
    expect(find.text('Order executed'), findsNothing);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('a failure shows its message, and Try again loads the order', (
    tester,
  ) async {
    var calls = 0;
    when(() => mockGetOrderByIdUseCase.call(orderId: 'o1')).thenAnswer((_) {
      calls++;
      if (calls == 1) throw const PortfolioStorageException('Could not read');
      return tTcsBuyOrder;
    });
    await openReceiptFromPreviousScreen(tester, 'o1');
    expect(find.text('Could not read'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Order executed'), findsOneWidget);
  });

  group('navigation', () {
    testWidgets('Done returns to the screen the receipt was opened from', (
      tester,
    ) async {
      stubOrder('o1', tTcsBuyOrder);
      await openReceiptFromPreviousScreen(tester, 'o1');

      await tester.tap(find.widgetWithText(FilledButton, 'Done'));
      await tester.pumpAndSettle();

      expect(find.text('Previous screen'), findsOneWidget);
      expect(find.byType(OrderReceiptPage), findsNothing);
    });
  });
}
