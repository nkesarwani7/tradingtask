import 'package:equatable/equatable.dart';

sealed class OrdersEvent extends Equatable {
  const OrdersEvent();

  @override
  List<Object> get props => [];
}

/// Starts listening to the order history. Added once, when the page opens.
final class OrdersSubscriptionRequested extends OrdersEvent {
  const OrdersSubscriptionRequested();
}
