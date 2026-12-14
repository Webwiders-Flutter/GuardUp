import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/body_guard/data/models/user_availability.model.dart';
import 'package:guardup/features/booking/bloc/booking_period/booking_period_cubit.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockBookingRepository extends Mock implements BookingRepository {}

void main() {
  late _MockBookingRepository repository;

  setUp(() => repository = _MockBookingRepository());

  const day = UserAvailabilityModel(id: 'd', userId: 'u');

  blocTest<BookingPeriodCubit, ApiState<List<UserAvailabilityModel>>>(
    'loads the weekly availability of the guard',
    build: () {
      when(() => repository.getWeeklyAvailability('guard'))
          .thenAnswer((_) async => [day]);
      return BookingPeriodCubit(repository);
    },
    act: (cubit) => cubit.loadAvailability('guard'),
    expect: () => [
      isA<ApiState<List<UserAvailabilityModel>>>().having(
        (s) => s.isLoading,
        'isLoading',
        true,
      ),
      isA<ApiState<List<UserAvailabilityModel>>>().having(
        (s) => s.dataOrNull,
        'data',
        [day],
      ),
    ],
  );

  blocTest<BookingPeriodCubit, ApiState<List<UserAvailabilityModel>>>(
    'keeps the failure when loading fails',
    build: () {
      when(() => repository.getWeeklyAvailability('guard'))
          .thenThrow(Exception('offline'));
      return BookingPeriodCubit(repository);
    },
    act: (cubit) => cubit.loadAvailability('guard'),
    skip: 1,
    expect: () => [
      isA<ApiState<List<UserAvailabilityModel>>>()
          .having((s) => s.isFailure, 'isFailure', true)
          .having((s) => s.errorOrNull, 'error', isA<ApiException>()),
    ],
  );
}
