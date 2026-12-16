import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:guardup/core/services/geocoding/timezone.service.dart';
import 'package:guardup/core/services/location/geolocator_location.service.dart';
import 'package:guardup/core/services/location/network_location.service.dart';

class _MockLocation extends Mock implements GeolocatorLocationService {}

class _MockNetwork extends Mock implements NetworkLocationService {}

void main() {
  late _MockLocation location;
  late _MockNetwork network;
  late TimezoneService service;

  setUp(() {
    location = _MockLocation();
    network = _MockNetwork();
    service = TimezoneService(location: location, network: network);
  });

  test(
    'uses the stored coordinates first, without asking the device',
    () async {
      expect(
        await service.resolve(latitude: 51.5, longitude: -0.12),
        'Europe/London',
      );
      verifyZeroInteractions(location);
      verifyZeroInteractions(network);
    },
  );

  test(
    'without coordinates and without device access, uses the network',
    () async {
      when(() => location.ensureAccess()).thenThrow(Exception('denied'));
      when(() => network.locate()).thenAnswer(
        (_) async => AppLocation(
          latitude: 40.7,
          longitude: -74.0,
          timestamp: DateTime(2026),
        ),
      );

      expect(await service.resolve(), 'America/New_York');
    },
  );

  test('is null when nothing gives a position', () async {
    when(() => location.ensureAccess()).thenThrow(Exception('denied'));
    when(() => network.locate()).thenAnswer((_) async => null);

    expect(await service.resolve(), isNull);
  });
}
