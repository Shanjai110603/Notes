/// Typed application errors.
abstract class AppException implements Exception {
  final String message;
  final dynamic cause;

  const AppException(this.message, [this.cause]);

  @override
  String toString() =>
      '$runtimeType: $message${cause != null ? ' (Cause: $cause)' : ''}';
}

class DatabaseException extends AppException {
  const DatabaseException(super.message, [super.cause]);
}

class SecurityException extends AppException {
  const SecurityException(super.message, [super.cause]);
}

class BackupException extends AppException {
  const BackupException(super.message, [super.cause]);
}

class StorageException extends AppException {
  const StorageException(super.message, [super.cause]);
}

class NotFoundException extends AppException {
  const NotFoundException(super.message, [super.cause]);
}

class ValidationException extends AppException {
  const ValidationException(super.message, [super.cause]);
}
