/// A backup's rows could not be read: a field is missing or of the wrong
/// type, a value is out of range, or a link is broken. Nothing changed.
final class DamagedBackupException implements Exception {
  /// Wraps the [cause] the rows were refused for.
  const new(this.cause);

  /// Why the rows were refused.
  final Object cause;

  @override
  String toString() => 'DamagedBackupException: $cause';
}
