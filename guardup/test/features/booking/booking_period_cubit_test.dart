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

  blocTest<BookingPeriodCubit, ApiState<GuardAvailabilities>>(
    'loads the weekly availability of each guard',
    build: () {
      when(() => repository.getWeeklyAvailability('guard'))
          .thenAnswer((_) async => [day]);
      return BookingPeriodCubit(repository);
    },
    act: (cubit) => cubit.loadAvailabilities(['guard']),
    expect: () => [
      isA<ApiState<GuardAvailabilities>>().having(
        (s) => s.isLoading,
        'isLoading',
        true,
      ),
      isA<ApiState<GuardAvailabilities>>().having((s) => s.dataOrNull, 'data', {
        'guard': [day],
      }),
    ],
  );

  blocTest<BookingPeriodCubit, ApiState<GuardAvailabilities>>(
    'keeps the failure when loading fails',
    build: () {
      when(() => repository.getWeeklyAvailability('guard'))
          .thenThrow(Exception('offline'));
      return BookingPeriodCubit(repository);
    },
    act: (cubit) => cubit.loadAvailabilities(['guard']),
    skip: 1,
    expect: () => [
      isA<ApiState<GuardAvailabilities>>()
          .having((s) => s.isFailure, 'isFailure', true)
          .having((s) => s.errorOrNull, 'error', isA<ApiException>()),
    ],
  );
}
