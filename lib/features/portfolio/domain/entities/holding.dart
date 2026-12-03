import 'package:equatable/equatable.dart';

/// The shares of one stock the user owns, and what they paid for them.
///
/// The cost is stored as the exact total, [totalInvestedPaise], not as an
/// average. The average is calculated from it when needed, so rounding never
/// builds up over many buys.
///
/// Immutable. A holding with no shares does not exist; it is removed.
class Holding extends Equatable {
  Holding({
    required this.symbol,
    required this.quantity,
    required this.totalInvestedPaise,
  }) {
    if (symbol.isEmpty) {
      throw ArgumentError.value(symbol, 'symbol', 'must not be empty');
    }
    if (quantity < 1) {
      throw ArgumentError.value(quantity, 'quantity', 'must be at least 1');
    }
    if (totalInvestedPaise < 0) {
      throw ArgumentError.value(
        totalInvestedPaise,
        'totalInvestedPaise',
        'must not be negative',
      );
    }
  }

  final String symbol;
  final int quantity;

  /// What the shares still held cost in total.
  final int totalInvestedPaise;

  /// Average cost of one share, rounded half-up to the nearest paise.
  /// Example: 40005 paise for 4 shares = 10001.25 → 10001.
  /// A remainder of at least half the quantity rounds up. Uses quotient and
  /// remainder, so no step adds to or multiplies the total.
  int get averagePricePaise {
    final quotient = totalInvestedPaise ~/ quantity;
    final remainder = totalInvestedPaise % quantity;
    return quotient + (remainder * 2 >= quantity ? 1 : 0);
  }

  /// What the shares are worth at [pricePaise], e.g. the live price.
  int currentValuePaise(int pricePaise) => quantity * pricePaise;

  /// Profit (positive) or loss (negative) at [pricePaise].
  int profitLossPaise(int pricePaise) =>
      currentValuePaise(pricePaise) - totalInvestedPaise;

  /// Profit or loss as a share of the cost, in basis points (1 bp = 0.01 %),
  /// truncated toward zero like Quote.changeBasisPoints. 125 means +1.25 %.
  int profitLossBasisPoints(int pricePaise) {
    if (totalInvestedPaise == 0) return 0;
    return profitLossPaise(pricePaise) * 10000 ~/ totalInvestedPaise;
  }

  /// Adds [buyQuantity] shares bought at [pricePaise] each. The cost of the
  /// new shares is added exactly, with no rounding.
  Holding buy(int buyQuantity, int pricePaise) {
    if (buyQuantity < 1) {
      throw ArgumentError.value(buyQuantity, 'buyQuantity', 'must be >= 1');
    }
    if (pricePaise <= 0) {
      throw ArgumentError.value(pricePaise, 'pricePaise', 'must be positive');
    }
    return Holding(
      symbol: symbol,
      quantity: quantity + buyQuantity,
      totalInvestedPaise: totalInvestedPaise + buyQuantity * pricePaise,
    );
  }

  /// Removes [sellQuantity] shares. Returns null when no shares are left.
  ///
  /// Rounding rule for a partial sell: the cost kept is the exact
  /// proportional cost of the shares still held, rounded half-up to the
  /// nearest paise:
  ///
  ///     remaining = roundHalfUp(totalInvested × remainingQuantity / quantity)
  ///
  /// The cost removed is `totalInvested − remaining`, so the two parts always
  /// add up to the old total and no paise is lost or created.
  /// Example: 40005 paise for 4 shares, sell 1 → 30003.75 → 30004 kept.
  Holding? sell(int sellQuantity) {
    if (sellQuantity < 1 || sellQuantity > quantity) {
      throw ArgumentError.value(
        sellQuantity,
        'sellQuantity',
        'must be between 1 and $quantity',
      );
    }
    final remainingQuantity = quantity - sellQuantity;
    if (remainingQuantity == 0) return null;

    return Holding(
      symbol: symbol,
      quantity: remainingQuantity,
      totalInvestedPaise: _multiplyDivideRoundHalfUp(
        totalInvestedPaise,
        remainingQuantity,
        quantity,
      ),
    );
  }

  /// `value × multiplier / divisor`, rounded half-up. Uses BigInt because
  /// `totalInvested × remainingQuantity` can overflow an int (above about
  /// ₹6.79 crore invested in one stock) even when the result does not.
  static int _multiplyDivideRoundHalfUp(
    int value,
    int multiplier,
    int divisor,
  ) {
    final product = BigInt.from(value) * BigInt.from(multiplier);
    final bigDivisor = BigInt.from(divisor);
    // Adding half the divisor before dividing rounds to the nearest integer,
    // with an exact half rounded up.
    return ((product + bigDivisor ~/ BigInt.two) ~/ bigDivisor).toInt();
  }

  @override
  List<Object?> get props => [symbol, quantity, totalInvestedPaise];
}
