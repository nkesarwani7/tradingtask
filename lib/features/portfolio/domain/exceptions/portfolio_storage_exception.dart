import '../../../../core/error/app_exception.dart';

/// Thrown when the saved portfolio cannot be read, or a portfolio cannot be
/// saved. [message] can be shown to the user as it is.
class PortfolioStorageException extends AppException {
  const PortfolioStorageException(super.message);
}
