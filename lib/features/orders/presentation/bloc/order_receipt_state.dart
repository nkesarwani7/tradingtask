import 'package:equatable/equatable.dart';

import '../../../portfolio/domain/entities/order.dart';

enum OrderReceiptStatus { initial, loading, success, notFound, failure }

/// Holds only the order; no copyWith, since each load replaces the whole state.
final class OrderReceiptState extends Equatable {
  const OrderReceiptState({
    this.status = OrderReceiptStatus.initial,
    this.order,
    this.errorMessage,
  });

  final OrderReceiptStatus status;

  final Order? order;

  final String? errorMessage;

  @override
  List<Object?> get props => [status, order, errorMessage];
}
