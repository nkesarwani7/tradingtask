import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/orders/presentation/bloc/orders_bloc.dart';
import 'package:tradingtask/features/orders/presentation/bloc/orders_event.dart';
import 'package:tradingtask/features/orders/presentation/bloc/orders_state.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/portfolio_storage_exception.dart';

import '../../../../helpers/test_data.dart';

// Bloc test: add an event, then check the states the bloc emits. The use
// case is a mock whose stream we feed by hand.
void main() {
  late MockWatchOrdersUseCase mockWatchOrdersUseCase;
  late StreamController<List<Order>> ordersController;

  const loading = OrdersState(status: OrdersStatus.loading);

  setUp(() {
    mockWatchOrdersUseCase = MockWatchOrdersUseCase();
    // Single-subscription: events added before the bloc listens are kept.
    ordersController = StreamController<List<Order>>();
    when(() => mockWatchOrdersUseCase.call())
        .thenAnswer((_) => ordersController.stream);
  });

  tearDown(() {
    // Not awaited: an un-listened controller's close() never completes.
    ordersController.close();
  });

  OrdersBloc buildBloc() => OrdersBloc(mockWatchOrdersUseCase);

  blocTest<OrdersBloc, OrdersState>(
    'emits loading, then the orders newest first',
    build: buildBloc,
    act: (bloc) {
      bloc.add(const OrdersSubscriptionRequested());
      ordersController.add([tInfyBuyOrder, tTcsBuyOrder]);
    },
    expect: () => [
      loading,
      OrdersState(
        status: OrdersStatus.success,
        orders: [tInfyBuyOrder, tTcsBuyOrder],
      ),
    ],
  );

  blocTest<OrdersBloc, OrdersState>(
    'a new order from the stream updates the list',
    build: buildBloc,
    act: (bloc) async {
      bloc.add(const OrdersSubscriptionRequested());
      ordersController.add([tTcsBuyOrder]);
      await pumpEventQueue();
      ordersController.add([tInfyBuyOrder, tTcsBuyOrder]);
    },
    skip: 2,
    expect: () => [
      OrdersState(
        status: OrdersStatus.success,
        orders: [tInfyBuyOrder, tTcsBuyOrder],
      ),
    ],
  );

  blocTest<OrdersBloc, OrdersState>(
    'a storage error emits failure with its message',
    build: buildBloc,
    act: (bloc) {
      bloc.add(const OrdersSubscriptionRequested());
      ordersController.addError(
        const PortfolioStorageException(
          'Your saved portfolio could not be read.',
        ),
      );
    },
    expect: () => [
      loading,
      const OrdersState(
        status: OrdersStatus.failure,
        errorMessage: 'Your saved portfolio could not be read.',
      ),
    ],
  );
}
