import '../../../../core/error/app_exception.dart';

/// Thrown when an order breaks a trading rule, e.g. not enough cash or
/// shares. Nothing is changed, and [message] can be shown to the user.
class TradeException extends AppException {
  const TradeException(super.message);
}
