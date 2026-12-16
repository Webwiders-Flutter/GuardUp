import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/booking/bloc/booking_count/booking_count_bloc.dart';
import 'package:guardup/features/booking/data/enums/booking_status.enum.dart';
import 'package:guardup/features/booking/data/models/booking_filters.model.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockBookingRepository extends Mock implements BookingRepository {}

void main() {
  late _MockBookingRepository repository;
  const filters = BookingFilters(
    bodyguardId: 'bg_1',
    statuses: [BookingStatus.confirmed, BookingStatus.completed],
  );

  setUpAll(() => registerFallbackValue(const BookingFilters()));
  setUp(() => repository = _MockBookingRepository());

  blocTest<BookingCountBloc, ApiState<int>>(
    'counts the bookings matching the filters',
    build: () {
      when(() => repository.count(any())).thenAnswer((_) async => 7);
      return BookingCountBloc(repository, filters: filters);
    },
    act: (bloc) => bloc.add(const BookingCountRequested()),
    expect: () => [const ApiState<int>.loading(), const ApiState.success(7)],
    verify: (_) => verify(() => repository.count(filters)).called(1),
  );

  blocTest<BookingCountBloc, ApiState<int>>(
    'keeps the last number when a refresh fails',
    build: () {
      when(() => repository.count(any())).thenThrow(ApiException('offline'));
      return BookingCountBloc(repository, filters: filters);
    },
    seed: () => const ApiState.success(7),
    act: (bloc) => bloc.add(const BookingCountRequested()),
    verify: (bloc) {
      expect(bloc.state.isFailure, isTrue);
      expect(bloc.state.dataOrNull, 7);
    },
  );
}
