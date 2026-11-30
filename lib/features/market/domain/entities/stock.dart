import 'package:equatable/equatable.dart';

class Stock extends Equatable {
  const Stock({
    required this.symbol,
    required this.name,
    required this.previousClosePaise,
  });

  /// Unique identifier, e.g. "TCS".
  final String symbol;
  final String name;

  /// Yesterday's closing price. Used as the starting price and to
  /// calculate today's change.
  final int previousClosePaise;

  @override
  List<Object?> get props => [symbol, name, previousClosePaise];
}
