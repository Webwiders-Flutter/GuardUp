import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/services/location/geolocator_location.service.dart';
import 'package:guardup/core/utils/callback/async_callback.handler.dart';

void main() {
  test('asyncHandler turns a LocationException into an ApiException', () {
    final cases = {
      LocationFailure.serviceDisabled: ApiErrorType.serviceDisabled,
      LocationFailure.permissionDenied: ApiErrorType.permissionDenied,
      LocationFailure.permissionDeniedForever:
          ApiErrorType.permissionDeniedForever,
      LocationFailure.timeout: ApiErrorType.timeout,
      LocationFailure.unavailable: ApiErrorType.unknown,
    };

    for (final MapEntry(key: reason, value: type) in cases.entries) {
      expect(
        asyncHandler<void>(() async => throw LocationException(reason)),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', type)
              .having((e) => e.message, 'message', isNotEmpty),
        ),
        reason: '$reason',
      );
    }
  });
}
