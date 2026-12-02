import 'package:equatable/equatable.dart';

import '../../../portfolio/domain/entities/order.dart';

sealed class TradeTicketEvent extends Equatable {
  const TradeTicketEvent();

  @override
  List<Object> get props => [];
}

/// The ticket was opened for [symbol], with Buy or Sell preselected.
/// Added once, when the page opens.
final class TradeTicketStarted extends TradeTicketEvent {
  const TradeTicketStarted({required this.symbol, required this.side});

  final String symbol;
  final OrderSide side;

  @override
  List<Object> get props => [symbol, side];
}

final class TradeSideChanged extends TradeTicketEvent {
  const TradeSideChanged(this.side);

  final OrderSide side;

  @override
  List<Object> get props => [side];
}

/// The quantity field changed. [text] is exactly what the user typed.
final class TradeQuantityChanged extends TradeTicketEvent {
  const TradeQuantityChanged(this.text);

  final String text;

  @override
  List<Object> get props => [text];
}

final class TradeOrderSubmitted extends TradeTicketEvent {
  const TradeOrderSubmitted();
}
