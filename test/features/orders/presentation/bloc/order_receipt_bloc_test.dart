import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/orders/presentation/bloc/order_receipt_bloc.dart';
import 'package:tradingtask/features/orders/presentation/bloc/order_receipt_event.dart';
import 'package:tradingtask/features/orders/presentation/bloc/order_receipt_state.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/portfolio_storage_exception.dart';

import '../../../../helpers/test_data.dart';

// Bloc test: add an event, then check the states the bloc emits. The use
// case is a mock, so no repository is involved.
void main() {
  late MockGetOrderByIdUseCase mockGetOrderByIdUseCase;

  const loading = OrderReceiptState(status: OrderReceiptStatus.loading);

  setUp(() {
    mockGetOrderByIdUseCase = MockGetOrderByIdUseCase();
  });

  OrderReceiptBloc buildBloc() => OrderReceiptBloc(mockGetOrderByIdUseCase);

  blocTest<OrderReceiptBloc, OrderReceiptState>(
    'emits loading, then success with the order',
    setUp: () {
      when(() => mockGetOrderByIdUseCase.call(orderId: 'o1'))
          .thenReturn(tTcsBuyOrder);
    },
    build: buildBloc,
    act: (bloc) => bloc.add(const OrderReceiptRequested('o1')),
    expect: () => [
      loading,
      OrderReceiptState(
        status: OrderReceiptStatus.success,
        order: tTcsBuyOrder,
      ),
    ],
    verify: (_) {
      // The id from the event is passed to the use case unchanged.
      verify(() => mockGetOrderByIdUseCase.call(orderId: 'o1')).called(1);
      verifyNoMoreInteractions(mockGetOrderByIdUseCase);
    },
  );

  blocTest<OrderReceiptBloc, OrderReceiptState>(
    'an unknown order id emits not found',
    setUp: () {
      when(() => mockGetOrderByIdUseCase.call(orderId: 'missing'))
          .thenReturn(null);
    },
    build: buildBloc,
    act: (bloc) => bloc.add(const OrderReceiptRequested('missing')),
    expect: () => [
      loading,
      const OrderReceiptState(status: OrderReceiptStatus.notFound),
    ],
  );

  blocTest<OrderReceiptBloc, OrderReceiptState>(
    'a storage error emits failure with its message',
    setUp: () {
      when(() => mockGetOrderByIdUseCase.call(orderId: 'o1')).thenThrow(
        const PortfolioStorageException(
          'Your saved portfolio could not be read.',
        ),
      );
    },
    build: buildBloc,
    act: (bloc) => bloc.add(const OrderReceiptRequested('o1')),
    expect: () => [
      loading,
      const OrderReceiptState(
        status: OrderReceiptStatus.failure,
        errorMessage: 'Your saved portfolio could not be read.',
      ),
    ],
  );
}
