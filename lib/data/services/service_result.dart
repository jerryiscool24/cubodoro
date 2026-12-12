import 'package:flutter/foundation.dart';

/// What a platform service call came to: a [ServiceSuccess] with its value,
/// or a [ServiceFailure] holding the error the platform raised.
///
/// Services catch and log platform errors and return them as a failure, so
/// nothing above the data layer ever sees a raw exception.
sealed class ServiceResult<T> {
  const new();

  /// Whether the call succeeded.
  bool get isSuccess => this is ServiceSuccess<T>;
}

/// The call succeeded with [value].
final class ServiceSuccess<T> extends ServiceResult<T> {
  /// Creates a success holding [value].
  const new(this.value);

  /// What the call returned.
  final T value;

  @override
  String toString() => 'ServiceSuccess($value)';
}

/// The call failed with [error].
final class ServiceFailure<T> extends ServiceResult<T> {
  /// Creates a failure holding [error] and where it was raised.
  const new(this.error, [this.stackTrace]);

  /// What the platform raised.
  final Object error;

  /// Where [error] was raised, if known.
  final StackTrace? stackTrace;

  @override
  String toString() => 'ServiceFailure($error)';
}

/// Runs [body], returning its value as a [ServiceSuccess], or, if it throws,
/// logging the error under [service] and returning a [ServiceFailure].
Future<ServiceResult<T>> guardService<T>(
  String service,
  Future<T> Function() body,
) async {
  try {
    return ServiceSuccess(await body());
  } on Object catch (error, stackTrace) {
    debugPrint('$service: $error');
    return ServiceFailure(error, stackTrace);
  }
}
