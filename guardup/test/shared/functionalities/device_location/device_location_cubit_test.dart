import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/services/location/geolocator_location.service.dart';
import 'package:guardup/core/services/location/network_location.service.dart';
import 'package:guardup/shared/functionalities/device_location/device_location.dart';
import 'package:guardup/shared/models/geo_point.model.dart';
import 'package:mocktail/mocktail.dart';

class MockLocationService extends Mock implements GeolocatorLocationService {}

class MockNetworkLocationService extends Mock
    implements NetworkLocationService {}

AppLocation _fix(double lat, double lng) => AppLocation(
  latitude: lat,
  longitude: lng,
  timestamp: DateTime.now(),
  accuracy: 20,
);

void main() {
  late MockLocationService location;
  late MockNetworkLocationService network;

  setUpAll(() {
    registerFallbackValue(LocationRequestConfig.currentFix);
    registerFallbackValue(Duration.zero);
  });

  setUp(() {
    location = MockLocationService();
    network = MockNetworkLocationService();
  });

  DeviceLocationCubit build() =>
      DeviceLocationCubit(location: location, network: network);

  void granted() =>
      when(() => location.ensureAccess())
          .thenAnswer((_) async => LocationAccess.granted);

  void deviceFix() => when(
    () => location.getBestLocation(
      maxAge: any(named: 'maxAge'),
      config: any(named: 'config'),
    ),
  ).thenAnswer((_) async => _fix(28.6, 77.2));

  blocTest<DeviceLocationCubit, DeviceLocationState>(
    'uses the device position when permission is granted',
    build: () {
      granted();
      deviceFix();
      return build();
    },
    act: (cubit) => cubit.resolve(),
    expect: () => [
      isA<DeviceLocationState>().having(
        (s) => s.status.isLoading,
        'loading',
        true,
      ),
      isA<DeviceLocationState>()
          .having((s) => s.point, 'point', const GeoPoint(28.6, 77.2))
          .having(
            (s) => s.status.dataOrNull?.source,
            'source',
            DeviceLocationSource.device,
          )
          .having((s) => s.access, 'access', LocationAccess.granted),
    ],
    verify: (_) => verifyNever(() => network.locate()),
  );

  blocTest<DeviceLocationCubit, DeviceLocationState>(
    'falls back to the network when permission is refused',
    build: () {
      when(() => location.ensureAccess())
          .thenAnswer((_) async => LocationAccess.deniedForever);
      when(() => network.locate()).thenAnswer((_) async => _fix(19.07, 72.87));
      return build();
    },
    act: (cubit) => cubit.resolve(),
    skip: 1,
    expect: () => [
      isA<DeviceLocationState>()
          .having((s) => s.point, 'point', const GeoPoint(19.07, 72.87))
          .having(
            (s) => s.status.dataOrNull?.source,
            'source',
            DeviceLocationSource.network,
          )
          .having((s) => s.access, 'access', LocationAccess.deniedForever),
    ],
    verify: (_) => verifyNever(
      () => location.getBestLocation(
        maxAge: any(named: 'maxAge'),
        config: any(named: 'config'),
      ),
    ),
  );

  blocTest<DeviceLocationCubit, DeviceLocationState>(
    'falls back to the network when GPS gives no fix in time',
    build: () {
      granted();
      when(
        () => location.getBestLocation(
          maxAge: any(named: 'maxAge'),
          config: any(named: 'config'),
        ),
      ).thenThrow(LocationException(LocationFailure.timeout));
      when(() => network.locate()).thenAnswer((_) async => _fix(19.07, 72.87));
      return build();
    },
    act: (cubit) => cubit.resolve(),
    skip: 1,
    expect: () => [
      isA<DeviceLocationState>().having(
        (s) => s.status.dataOrNull?.source,
        'source',
        DeviceLocationSource.network,
      ),
    ],
  );

  blocTest<DeviceLocationCubit, DeviceLocationState>(
    'fails (settled, no point) when neither source works',
    build: () {
      when(() => location.ensureAccess())
          .thenAnswer((_) async => LocationAccess.serviceDisabled);
      when(() => network.locate()).thenAnswer((_) async => null);
      return build();
    },
    act: (cubit) => cubit.resolve(),
    skip: 1,
    expect: () => [
      isA<DeviceLocationState>()
          .having((s) => s.status.isFailure, 'failure', true)
          .having((s) => s.isSettled, 'settled', true)
          .having((s) => s.point, 'point', isNull)
          .having((s) => s.access, 'access', LocationAccess.serviceDisabled),
    ],
  );

  blocTest<DeviceLocationCubit, DeviceLocationState>(
    'a fresh position is not resolved again unless forced',
    build: () {
      granted();
      deviceFix();
      return build();
    },
    act: (cubit) async {
      await cubit.resolve();
      await cubit.resolve();
      await cubit.resolve(force: true);
    },
    verify: (_) => verify(() => location.ensureAccess()).called(2),
  );
}
