import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/app/router/route_names.dart';
import 'package:tradingtask/app/router/route_paths.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/orders/presentation/bloc/orders_bloc.dart';
import 'package:tradingtask/features/orders/presentation/pages/orders_page.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';

import '../../../../helpers/test_data.dart';

// Widget test: renders OrdersPage inside a small GoRouter. OrdersPage calls
// sl<OrdersBloc>(), so we register a real OrdersBloc that uses a mocked
// WatchOrdersUseCase whose stream the test feeds by hand.
void main() {
  late MockWatchOrdersUseCase mockWatchOrdersUseCase;
  late StreamController<List<Order>> ordersController;

  setUp(() {
    mockWatchOrdersUseCase = MockWatchOrdersUseCase();
    ordersController = StreamController<List<Order>>.broadcast();
    when(() => mockWatchOrdersUseCase.call())
        .thenAnswer((_) => ordersController.stream);
    sl.registerFactory<OrdersBloc>(() => OrdersBloc(mockWatchOrdersUseCase));
  });

  tearDown(() async {
    await sl.reset();
    await ordersController.close();
  });

  /// The Orders page with a stand-in receipt route that shows its order id.
  Future<void> pumpOrdersPage(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: RoutePaths.orders,
      routes: [
        GoRoute(
          path: RoutePaths.orders,
          name: RouteNames.orders,
          builder: (_, _) => const OrdersPage(),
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
    await tester.pump();
  }

  /// Sends [orders] through the stream and rebuilds.
  Future<void> emitOrders(WidgetTester tester, List<Order> orders) async {
    ordersController.add(orders);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('with no orders, shows "No orders yet"', (tester) async {
    await pumpOrdersPage(tester);

    await emitOrders(tester, []);

    expect(find.text('No orders yet'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('shows each order with side, symbol, quantity, price, total '
      'and time, newest first', (tester) async {
    final sell = Order(
      id: 's1',
      symbol: 'TCS',
      side: OrderSide.sell,
      quantity: 1,
      pricePaise: 390000,
      executedAt: tOrderTime,
    );
    await pumpOrdersPage(tester);

    await emitOrders(tester, [sell, tInfyBuyOrder, tTcsBuyOrder]);

    expect(find.text('SELL  TCS'), findsOneWidget);
    expect(find.text('₹3,900.00'), findsOneWidget);

    // tTcsBuyOrder: buy 2 TCS @ ₹3,855.75 = ₹7,711.50, 2 Dec 2026 10:30.
    expect(find.text('BUY  TCS'), findsOneWidget);
    expect(find.text('2 × ₹3,855.75\nDec 2, 2026, 10:30 AM'), findsOneWidget);
    expect(find.text('₹7,711.50'), findsOneWidget);
    // tInfyBuyOrder: buy 1 INFY @ ₹1,554.10, five minutes later.
    expect(find.text('BUY  INFY'), findsOneWidget);
    expect(find.text('1 × ₹1,554.10\nDec 2, 2026, 10:35 AM'), findsOneWidget);
    // Newest first: INFY is above TCS.
    expect(
      tester.getTopLeft(find.text('BUY  INFY')).dy,
      lessThan(tester.getTopLeft(find.text('BUY  TCS')).dy),
    );
  });

  testWidgets('a new order appears without reopening the page', (tester) async {
    await pumpOrdersPage(tester);
    await emitOrders(tester, [tTcsBuyOrder]);
    expect(find.byType(ListTile), findsOneWidget);

    await emitOrders(tester, [tInfyBuyOrder, tTcsBuyOrder]);

    expect(find.byType(ListTile), findsNWidgets(2));
  });

  testWidgets('tapping an order opens its receipt', (tester) async {
    await pumpOrdersPage(tester);
    await emitOrders(tester, [tInfyBuyOrder, tTcsBuyOrder]);

    await tester.tap(find.text('BUY  TCS'));
    await tester.pumpAndSettle();

    expect(find.text('Receipt o1'), findsOneWidget);
  });
}
