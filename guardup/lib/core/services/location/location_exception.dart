import 'models/location_types.dart';

/// A location read that failed, with the [reason] callers can act on
/// (e.g. show "Open settings" for [LocationFailure.permissionDeniedForever]).
///
/// Deliberately plain: no messages, no translations and no app error types, so
/// this folder can be reused in another project. The app turns it into its own
/// error type at one place (`core/error/location_error.dart`).
final class LocationException implements Exception {
  const LocationException(this.reason, {this.cause, this.stackTrace});

  final LocationFailure reason;

  /// The plugin error behind it, for logs.
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => 'LocationException($reason, cause: $cause)';
}
