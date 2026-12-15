import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/services/geocoding/current_place.service.dart';
import 'package:guardup/shared/functionalities/device_location/device_location.dart';
import 'package:guardup/shared/models/geo_point.model.dart';
import 'package:mocktail/mocktail.dart';

class _MockCurrentPlaceService extends Mock implements CurrentPlaceService {}

void main() {
  late _MockCurrentPlaceService service;

  setUp(() => service = _MockCurrentPlaceService());

  const place = GeoPlace(label: '1 Main St', point: GeoPoint(40.1, -74.2));

  blocTest<CurrentPlaceCubit, GeoPlace?>(
    'emits the current place',
    build: () {
      when(() => service.resolve()).thenAnswer((_) async => place);
      return CurrentPlaceCubit(service);
    },
    act: (cubit) => cubit.resolve(),
    expect: () => [place],
  );

  blocTest<CurrentPlaceCubit, GeoPlace?>(
    'emits nothing when no position is found',
    build: () {
      when(() => service.resolve()).thenAnswer((_) async => null);
      return CurrentPlaceCubit(service);
    },
    act: (cubit) => cubit.resolve(),
    expect: () => <GeoPlace?>[],
  );

  blocTest<CurrentPlaceCubit, GeoPlace?>(
    'ignores a place without an address',
    build: () {
      when(() => service.resolve()).thenAnswer(
        (_) async => const GeoPlace(label: '', point: GeoPoint(1, 2)),
      );
      return CurrentPlaceCubit(service);
    },
    act: (cubit) => cubit.resolve(),
    expect: () => <GeoPlace?>[],
  );
}
