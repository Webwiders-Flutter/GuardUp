import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/features/booking/bloc/booking_tracking/booking_tracking_cubit.dart';
import 'package:guardup/features/booking/data/models/booking.model.dart';
import 'package:guardup/features/booking/data/models/booking_location_share.model.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:guardup/features/booking/presentation/models/tracked_point.dart';
import 'package:mocktail/mocktail.dart';

class _MockBookingRepository extends Mock implements BookingRepository {}

void main() {
  late _MockBookingRepository repository;
  late StreamController<List<BookingLocationShareModel>> controller;

  BookingLocationShareModel share({double? lat, double? lng}) =>
      BookingLocationShareModel(
        id: 'sh_1',
        bookingId: 'bk_1',
        bodyguardId: 'bg_1',
        lat: lat,
        lng: lng,
        expiresAt: DateTime(2027),
      );

  final booking = BookingModel(
    id: 'bk_1',
    bookingNumber: 'BK-1',
    customerId: 'cust_1',
    createdAt: DateTime(2026, 12, 1),
  );

  setUp(() {
    repository = _MockBookingRepository();
    controller = StreamController<List<BookingLocationShareModel>>();
    when(() => repository.getDetails('bk_1')).thenAnswer((_) async => booking);
    when(() => repository.watchLocationShares('bk_1'))
        .thenAnswer((_) => controller.stream);
  });

  tearDown(() {
    unawaited(controller.close());
  });

  test('loads the booking, then follows the stream', () async {
    final cubit = BookingTrackingCubit(repository);
    await cubit.start('bk_1');
    expect(cubit.state.booking.dataOrNull, booking);
    expect(cubit.state.shares, isEmpty);

    controller.add([share(lat: 1, lng: 2)]);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.shares.single.lat, 1);
    await cubit.close();
  });

  test('closing the cubit cancels the stream', () async {
    final cubit = BookingTrackingCubit(repository);
    await cubit.start('bk_1');
    expect(controller.hasListener, isTrue);
    await cubit.close();
    expect(controller.hasListener, isFalse);
  });

  test('TrackedPoint skips guards without a position', () {
    final points = TrackedPoint.collect(
      booking: booking,
      shares: [share(), share(lat: 1, lng: 2)],
    );
    expect(points, hasLength(1));
    expect(points.single.id, 'bg_1');
    expect(points.single.isCustomer, isFalse);
  });
}
