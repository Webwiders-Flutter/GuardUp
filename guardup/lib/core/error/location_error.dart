import '/core/services/location/geolocator_location.service.dart';
import '/gen/app_localizations_en.dart';
import 'api_exception.dart';

/// The app's error for a [LocationException]. The location code itself carries
/// no messages or error types so it can be reused; this is the one place that
/// maps it, called by `asyncHandler`.
ApiException apiExceptionFromLocation(LocationException e) {
  final l10n = AppLocalizationsEn();
  final (message, type) = switch (e.reason) {
    LocationFailure.serviceDisabled => (
      l10n.locationServiceDisabled,
      ApiErrorType.serviceDisabled,
    ),
    LocationFailure.permissionDenied => (
      l10n.locationPermissionDenied,
      ApiErrorType.permissionDenied,
    ),
    LocationFailure.permissionDeniedForever => (
      l10n.locationPermissionDeniedForever,
      ApiErrorType.permissionDeniedForever,
    ),
    LocationFailure.backgroundPermissionRequired => (
      l10n.locationAlwaysRequired,
      ApiErrorType.permissionDeniedForever,
    ),
    LocationFailure.timeout => (l10n.locationTimeout, ApiErrorType.timeout),
    LocationFailure.requestInProgress => (
      l10n.locationRequestInProgress,
      ApiErrorType.unknown,
    ),
    LocationFailure.permissionNotConfigured || LocationFailure.unavailable => (
      l10n.locationUnavailable,
      ApiErrorType.unknown,
    ),
  };
  return ApiException(
    message,
    type: type,
    raw: e.cause ?? e,
    stackTrace: e.stackTrace,
  );
}
