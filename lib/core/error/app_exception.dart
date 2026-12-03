/// Base class for the app's own errors. [message] can be shown to the user
/// as it is, so a BLoC only needs one check: `error is AppException`.
abstract class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}
