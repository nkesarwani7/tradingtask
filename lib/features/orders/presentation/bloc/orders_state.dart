import 'package:equatable/equatable.dart';

import '../../../portfolio/domain/entities/order.dart';

enum OrdersStatus { initial, loading, success, failure }

/// No copyWith: every update from the stream replaces the whole list.
final class OrdersState extends Equatable {
  const OrdersState({
    this.status = OrdersStatus.initial,
    this.orders = const [],
    this.errorMessage,
  });

  final OrdersStatus status;

  /// Executed orders, newest first.
  final List<Order> orders;

  final String? errorMessage;

  @override
  List<Object?> get props => [status, orders, errorMessage];
}
