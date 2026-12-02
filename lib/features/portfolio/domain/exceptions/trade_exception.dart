/// Thrown when an order breaks a trading rule, e.g. not enough cash or
/// shares. Nothing is changed, and [message] can be shown to the user.
class TradeException implements Exception {
  const TradeException(this.message);

  final String message;

  @override
  String toString() => message;
}
