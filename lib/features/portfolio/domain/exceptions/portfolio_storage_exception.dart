/// Thrown when the saved portfolio cannot be read, or a portfolio cannot be
/// saved. [message] can be shown to the user as it is.
class PortfolioStorageException implements Exception {
  const PortfolioStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}
