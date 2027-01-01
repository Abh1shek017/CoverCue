/// Base sealed exception type for predictable error handling across layers.
sealed class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

final class StorageException extends AppException {
  const StorageException(super.message, {super.cause});
}

final class NetworkException extends AppException {
  const NetworkException(super.message, {super.cause});
}

final class ScannerException extends AppException {
  const ScannerException(super.message, {super.cause});
}

final class OcrException extends AppException {
  const OcrException(super.message, {super.cause});
}

final class AiException extends AppException {
  const AiException(super.message, {super.cause});
}

final class FirebaseNotConfiguredException extends AppException {
  const FirebaseNotConfiguredException([
    super.message =
        'Firebase is not configured yet. Running in Local Demo Mode.',
  ]);
}

final class CloudSyncConfigurationException extends AppException {
  const CloudSyncConfigurationException(super.message, {super.cause});
}
