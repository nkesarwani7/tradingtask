import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../portfolio/domain/entities/order.dart';
import '../../../portfolio/domain/exceptions/portfolio_storage_exception.dart';
import '../../../portfolio/domain/usecases/watch_orders_usecase.dart';
import 'orders_event.dart';
import 'orders_state.dart';

/// The order history for the Orders tab. Each new order arrives through the
/// stream, so the list stays up to date while the tab is open.
class OrdersBloc extends Bloc<OrdersEvent, OrdersState> {
  final WatchOrdersUseCase _watchOrdersUseCase;

  OrdersBloc(this._watchOrdersUseCase) : super(const OrdersState()) {
    on<OrdersSubscriptionRequested>(_onSubscriptionRequested);
  }

  Future<void> _onSubscriptionRequested(
    OrdersSubscriptionRequested event,
    Emitter<OrdersState> emit,
  ) async {
    // Subscribe only once, even if the event is added again.
    if (state.status != OrdersStatus.initial) return;

    emit(const OrdersState(status: OrdersStatus.loading));

    // emit.forEach listens until the bloc is closed, then cancels the
    // subscription automatically.
    await emit.forEach<List<Order>>(
      _watchOrdersUseCase.call(),
      onData: (orders) =>
          OrdersState(status: OrdersStatus.success, orders: orders),
      onError: (error, stackTrace) => OrdersState(
        status: OrdersStatus.failure,
        errorMessage: error is PortfolioStorageException
            ? error.message
            : 'Could not load orders',
      ),
    );
  }
}
