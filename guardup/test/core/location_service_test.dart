import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/extensions/app_location.extension.dart';
import 'package:guardup/core/services/location/geolocator_location.service.dart';
import 'package:guardup/core/services/location/location.service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockGeolocatorPlatform extends Mock
    with MockPlatformInterfaceMixin
    implements GeolocatorPlatform {}

class FakeLocationSettings extends Fake implements LocationSettings {}

Position _position({
  double speed = 0,
  bool hasSpeed = true,
  double heading = 90,
  bool hasHeading = true,
  DateTime? timestamp,
  double accuracy = 5,
}) => Position(
  latitude: 28.6,
  longitude: 77.2,
  timestamp: timestamp ?? DateTime(2026, 12, 1),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: heading,
  headingAccuracy: 0,
  speed: speed,
  speedAccuracy: 0,
  hasAccuracy: true,
  hasSpeed: hasSpeed,
  hasHeading: hasHeading,
);

void main() {
  late MockGeolocatorPlatform platform;
  const service = GeolocatorLocationService();

  setUpAll(() => registerFallbackValue(FakeLocationSettings()));

  setUp(() {
    platform = MockGeolocatorPlatform();
    GeolocatorPlatform.instance = platform;
    when(() => platform.isLocationServiceEnabled())
        .thenAnswer((_) async => true);
  });

  void permission(LocationPermission value) =>
      when(() => platform.checkPermission()).thenAnswer((_) async => value);

  group('ensureAccess', () {
    test('reports GPS off without asking for permission', () async {
      when(() => platform.isLocationServiceEnabled())
          .thenAnswer((_) async => false);

      expect(await service.ensureAccess(), LocationAccess.serviceDisabled);
      verifyNever(() => platform.requestPermission());
    });

    test('asks when denied and returns the answer', () async {
      permission(LocationPermission.denied);
      when(() => platform.requestPermission())
          .thenAnswer((_) async => LocationPermission.whileInUse);

      expect(await service.ensureAccess(), LocationAccess.granted);
    });

    test('does not ask when request is false', () async {
      permission(LocationPermission.denied);

      expect(await service.ensureAccess(request: false), LocationAccess.denied);
      verifyNever(() => platform.requestPermission());
    });

    test('never re-asks when denied forever', () async {
      permission(LocationPermission.deniedForever);

      final access = await service.ensureAccess();
      expect(access, LocationAccess.deniedForever);
      expect(access.needsAppSettings, isTrue);
      verifyNever(() => platform.requestPermission());
    });

    test('always: upgrades while-in-use with a second request', () async {
      permission(LocationPermission.whileInUse);
      when(() => platform.requestPermission())
          .thenAnswer((_) async => LocationPermission.always);

      expect(
        await service.ensureAccess(always: true),
        LocationAccess.grantedAlways,
      );
      verify(() => platform.requestPermission()).called(1);
    });
  });

  group('requestAlwaysPermission', () {
    test('asks foreground first, then always', () async {
      permission(LocationPermission.denied);
      final answers = [
        LocationPermission.whileInUse,
        LocationPermission.always,
      ];
      when(() => platform.requestPermission())
          .thenAnswer((_) async => answers.removeAt(0));

      expect(
        await service.requestAlwaysPermission(),
        LocationPermissionLevel.always,
      );
      verify(() => platform.requestPermission()).called(2);
    });

    test('stops when foreground is refused', () async {
      permission(LocationPermission.denied);
      when(() => platform.requestPermission())
          .thenAnswer((_) async => LocationPermission.denied);

      expect(
        await service.requestAlwaysPermission(),
        LocationPermissionLevel.denied,
      );
      verify(() => platform.requestPermission()).called(1);
    });

    test('maps missing Info.plist / manifest keys', () async {
      permission(LocationPermission.whileInUse);
      when(() => platform.requestPermission())
          .thenThrow(const PermissionDefinitionsNotFoundException('missing'));

      expect(
        service.requestAlwaysPermission(),
        throwsA(
          isA<LocationException>().having(
            (e) => e.reason,
            'reason',
            LocationFailure.permissionNotConfigured,
          ),
        ),
      );
    });
  });

  group('getCurrentLocation', () {
    test('throws a typed ApiException when permission is denied forever', () {
      permission(LocationPermission.deniedForever);

      expect(
        service.getCurrentLocation(),
        throwsA(
          isA<LocationException>()
              .having(
                (e) => e.reason,
                'reason',
                LocationFailure.permissionDeniedForever,
              )
              .having((e) => e, 'is ApiException', isA<ApiException>())
              .having((e) => e.type, 'type', ApiErrorType.forbidden),
        ),
      );
    });

    test('maps the fix, turning unreported values into null', () async {
      permission(LocationPermission.whileInUse);
      when(
        () => platform.getCurrentPosition(
          locationSettings: any(named: 'locationSettings'),
        ),
      ).thenAnswer((_) async => _position(speed: 10, hasHeading: false));

      final location = await service.getCurrentLocation();
      expect(location.latitude, 28.6);
      expect(location.speed, 10);
      expect(location.speedKmh, 36);
      expect(location.heading, isNull);
      expect(location.altitude, isNull);
      expect(location.accuracy, 5);
    });

    test('maps a timeout', () {
      permission(LocationPermission.whileInUse);
      when(
        () => platform.getCurrentPosition(
          locationSettings: any(named: 'locationSettings'),
        ),
      ).thenThrow(TimeoutException('slow'));

      expect(
        service.getCurrentLocation(),
        throwsA(
          isA<LocationException>()
              .having((e) => e.reason, 'reason', LocationFailure.timeout)
              .having((e) => e.type, 'type', ApiErrorType.timeout),
        ),
      );
    });
  });

  group('getBestLocation', () {
    test('uses a fresh cached fix without GPS', () async {
      permission(LocationPermission.whileInUse);
      when(
        () => platform.getLastKnownPosition(
          forceLocationManager: any(named: 'forceLocationManager'),
        ),
      ).thenAnswer((_) async => _position(timestamp: DateTime.now()));

      await service.getBestLocation();
      verifyNever(
        () => platform.getCurrentPosition(
          locationSettings: any(named: 'locationSettings'),
        ),
      );
    });

    test('takes a fresh fix when the cache is too old', () async {
      permission(LocationPermission.whileInUse);
      when(
        () => platform.getLastKnownPosition(
          forceLocationManager: any(named: 'forceLocationManager'),
        ),
      ).thenAnswer(
        (_) async => _position(
          timestamp: DateTime.now().subtract(const Duration(hours: 1)),
        ),
      );
      when(
        () => platform.getCurrentPosition(
          locationSettings: any(named: 'locationSettings'),
        ),
      ).thenAnswer((_) async => _position());

      await service.getBestLocation();
      verify(
        () => platform.getCurrentPosition(
          locationSettings: any(named: 'locationSettings'),
        ),
      ).called(1);
    });
  });

  test('watchLocation turns plugin errors into LocationException', () {
    when(
      () => platform.getPositionStream(
        locationSettings: any(named: 'locationSettings'),
      ),
    ).thenAnswer((_) => Stream.error(const LocationServiceDisabledException()));

    expect(
      service.watchLocation(),
      emitsError(
        isA<LocationException>().having(
          (e) => e.reason,
          'reason',
          LocationFailure.serviceDisabled,
        ),
      ),
    );
  });
}
