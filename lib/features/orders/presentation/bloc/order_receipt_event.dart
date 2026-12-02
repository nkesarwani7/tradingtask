import 'package:equatable/equatable.dart';

sealed class OrderReceiptEvent extends Equatable {
  const OrderReceiptEvent();

  @override
  List<Object> get props => [];
}

/// Load the order with [orderId]. Added when the receipt page opens.
final class OrderReceiptRequested extends OrderReceiptEvent {
  const OrderReceiptRequested(this.orderId);

  final String orderId;

  @override
  List<Object> get props => [orderId];
}
