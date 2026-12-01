import '/core/error/api_exception.dart';
import '/gen/app_localizations_en.dart';
import 'models/location_types.dart';

/// A location read that failed, with the [reason] the UI can act on
/// (e.g. show "Open settings" for [LocationFailure.permissionDeniedForever]).
///
/// Extends [ApiException] so it passes through `asyncHandler` unchanged and
/// `context.apiErrorText` shows its message.
final class LocationException extends ApiException {
  LocationException(this.reason, {super.raw, super.stackTrace})
    : super(_message(reason), type: _type(reason));

  final LocationFailure reason;

  static String _message(LocationFailure reason) {
    final l10n = AppLocalizationsEn();
    return switch (reason) {
      LocationFailure.serviceDisabled => l10n.locationServiceDisabled,
      LocationFailure.permissionDenied => l10n.locationPermissionDenied,
      LocationFailure.permissionDeniedForever =>
        l10n.locationPermissionDeniedForever,
      LocationFailure.permissionNotConfigured => l10n.locationUnavailable,
      LocationFailure.requestInProgress => l10n.locationRequestInProgress,
      LocationFailure.timeout => l10n.locationTimeout,
      LocationFailure.unavailable => l10n.locationUnavailable,
    };
  }

  static ApiErrorType _type(LocationFailure reason) => switch (reason) {
    LocationFailure.permissionDenied ||
    LocationFailure.permissionDeniedForever => ApiErrorType.forbidden,
    LocationFailure.timeout => ApiErrorType.timeout,
    LocationFailure.serviceDisabled ||
    LocationFailure.permissionNotConfigured ||
    LocationFailure.requestInProgress ||
    LocationFailure.unavailable => ApiErrorType.unknown,
  };
}
