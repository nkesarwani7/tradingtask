import 'package:equatable/equatable.dart';

/// The live price of one stock at a moment in time.
class Quote extends Equatable {
  const Quote({
    required this.symbol,
    required this.pricePaise,
    required this.previousClosePaise,
  });

  final String symbol;
  final int pricePaise;
  final int previousClosePaise;

  int get changePaise => pricePaise - previousClosePaise;

  /// Today's change in basis points (1 bp = 0.01 %). 125 means +1.25 %.
  int get changeBasisPoints {
    if (previousClosePaise == 0) return 0;
    return changePaise * 10000 ~/ previousClosePaise;
  }

  Quote copyWithPrice(int newPricePaise) {
    return Quote(
      symbol: symbol,
      pricePaise: newPricePaise,
      previousClosePaise: previousClosePaise,
    );
  }

  @override
  List<Object?> get props => [symbol, pricePaise, previousClosePaise];
}
