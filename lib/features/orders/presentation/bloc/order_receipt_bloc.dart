import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../portfolio/domain/exceptions/portfolio_storage_exception.dart';
import '../../../portfolio/domain/usecases/get_order_by_id_usecase.dart';
import 'order_receipt_event.dart';
import 'order_receipt_state.dart';

/// Loads one executed order for the order receipt.
class OrderReceiptBloc extends Bloc<OrderReceiptEvent, OrderReceiptState> {
  final GetOrderByIdUseCase _getOrderByIdUseCase;

  OrderReceiptBloc(this._getOrderByIdUseCase)
    : super(const OrderReceiptState()) {
    on<OrderReceiptRequested>(_onRequested);
  }

  void _onRequested(
    OrderReceiptRequested event,
    Emitter<OrderReceiptState> emit,
  ) {
    emit(const OrderReceiptState(status: OrderReceiptStatus.loading));
    try {
      final order = _getOrderByIdUseCase.call(orderId: event.orderId);
      if (order == null) {
        emit(const OrderReceiptState(status: OrderReceiptStatus.notFound));
        return;
      }
      emit(OrderReceiptState(status: OrderReceiptStatus.success, order: order));
    } catch (error) {
      emit(
        OrderReceiptState(
          status: OrderReceiptStatus.failure,
          errorMessage: _messageFor(error),
        ),
      );
    }
  }

  String _messageFor(Object error) {
    if (error is PortfolioStorageException) return error.message;
    return 'Something went wrong. Please try again.';
  }
}
