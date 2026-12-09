import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/services/location/geolocator_location.service.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/booking/bloc/shared_location/shared_location_cubit.dart';
import 'package:guardup/features/booking/data/enums/shared_location_status.enum.dart';
import 'package:guardup/core/extensions/booking.extension.dart';
import 'package:guardup/features/booking/data/models/booking.model.dart';
import 'package:guardup/features/booking/data/models/booking_location_share.model.dart';
import 'package:guardup/features/booking/data/services/live_location_tracker.service.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockBookingRepository extends Mock implements BookingRepository {}

class _MockLocation extends Mock implements GeolocatorLocationService {}

class _MockTracker extends Mock implements LiveLocationTracker {}

void main() {
  late _MockBookingRepository repository;
  late _MockLocation location;
  late _MockTracker tracker;
  late SharedLocationCubit cubit;

  BookingModel booking(SharedLocationStatus status) => BookingModel(
    id: 'bk_1',
    bookingNumber: 'BK-1',
    customerId: 'cust_1',
    locationShares: [
      BookingLocationShareModel(
        id: 'sh_1',
        bookingId: 'bk_1',
        bodyguardId: 'bg_1',
        status: status,
        expiresAt: DateTime.now().add(const Duration(days: 1)),
      ),
    ],
    createdAt: DateTime(2026, 12, 1),
  );

  setUpAll(() {
    registerFallbackValue(SharedLocationStatus.paused);
    registerFallbackValue(
      const BackgroundLocationConfig(
        notificationTitle: '',
        notificationText: '',
      ),
    );
  });

  setUp(() {
    repository = _MockBookingRepository();
    location = _MockLocation();
    tracker = _MockTracker();
    when(() => tracker.stop(any())).thenAnswer((_) async {});
    cubit = SharedLocationCubit(
      repository,
      location: location,
      tracker: tracker,
    );
  });

  tearDown(() async => cubit.close());

  void stub(SharedLocationStatus status) => when(
    () => repository.updateSharedLocationStatus(
      bookingId: any(named: 'bookingId'),
      status: any(named: 'status'),
      reason: any(named: 'reason'),
    ),
  ).thenAnswer((_) async => booking(status));

  group('booking-level status from the guards\' rows', () {
    BookingLocationShareModel share(
      SharedLocationStatus status, {
      Duration expiresIn = const Duration(days: 1),
      String? reason,
    }) => BookingLocationShareModel(
      id: 'sh',
      bookingId: 'bk_1',
      bodyguardId: 'bg',
      status: status,
      reason: reason,
      expiresAt: DateTime.now().add(expiresIn),
    );

    BookingModel withShares(List<BookingLocationShareModel> shares) =>
        BookingModel(
          id: 'bk_1',
          bookingNumber: 'BK-1',
          customerId: 'c',
          locationShares: shares,
          createdAt: DateTime(2026, 12, 1),
        );

    test('no rows, or unknown status: paused', () {
      expect(withShares([]).sharedLocationStatus, SharedLocationStatus.paused);
      final json = share(SharedLocationStatus.approved).toJson()
        ..['status'] = 'something_new';
      expect(
        BookingLocationShareModel.fromJson(json).status,
        SharedLocationStatus.paused,
      );
    });

    test('approved beats pending beats rejected', () {
      expect(
        withShares([
          share(SharedLocationStatus.rejected),
          share(SharedLocationStatus.pending),
          share(SharedLocationStatus.approved),
        ]).sharedLocationStatus,
        SharedLocationStatus.approved,
      );
      expect(
        withShares([
          share(SharedLocationStatus.rejected),
          share(SharedLocationStatus.pending),
        ]).sharedLocationStatus,
        SharedLocationStatus.pending,
      );
    });

    test('expired rows no longer count', () {
      final expired = share(
        SharedLocationStatus.approved,
        expiresIn: const Duration(minutes: -1),
        reason: 'old',
      );
      final booking = withShares([expired]);
      expect(booking.sharedLocationStatus, SharedLocationStatus.paused);
      expect(booking.shareLocationReason, isNull);
    });

    test('the rejection reason stays on a re-requested row', () {
      final booking = withShares([
        share(SharedLocationStatus.pending, reason: 'Not now'),
      ]);
      expect(booking.shareLocationReason, 'Not now');
    });
  });

  test('request sends pending and emits loading then success', () async {
    stub(SharedLocationStatus.pending);
    final states = <ApiState<BookingModel>>[];
    final sub = cubit.stream.listen(states.add);

    await cubit.request('bk_1');
    await Future<void>.delayed(Duration.zero);

    expect(states.first.isLoading, isTrue);
    expect(
      states.last.dataOrNull?.sharedLocationStatus,
      SharedLocationStatus.pending,
    );
    verify(
      () => repository.updateSharedLocationStatus(
        bookingId: 'bk_1',
        status: SharedLocationStatus.pending,
        reason: null,
      ),
    ).called(1);
    await sub.cancel();
  });

  test('reject passes the reason', () async {
    stub(SharedLocationStatus.rejected);
    await cubit.reject('bk_1', reason: 'Not now');
    verify(
      () => repository.updateSharedLocationStatus(
        bookingId: 'bk_1',
        status: SharedLocationStatus.rejected,
        reason: 'Not now',
      ),
    ).called(1);
  });

  test('approve and pause send their statuses', () async {
    stub(SharedLocationStatus.approved);
    await cubit.approve('bk_1');
    await cubit.pause('bk_1');
    verify(
      () => repository.updateSharedLocationStatus(
        bookingId: 'bk_1',
        status: SharedLocationStatus.approved,
        reason: null,
      ),
    ).called(1);
    verify(
      () => repository.updateSharedLocationStatus(
        bookingId: 'bk_1',
        status: SharedLocationStatus.paused,
        reason: null,
      ),
    ).called(1);
  });

  group('guard approve', () {
    test('starts tracking once access is ready', () async {
      stub(SharedLocationStatus.approved);
      when(() => location.ensureAlwaysAccess()).thenAnswer((_) async {});

      await cubit.approve('bk_1', guardUserId: 'u_1');

      expect(cubit.state.isSuccess, isTrue);
      verify(
        () => tracker.start(
          bookingId: 'bk_1',
          background: any(named: 'background'),
        ),
      ).called(1);
    });

    test('a refused permission keeps the booking pending', () async {
      when(() => location.ensureAlwaysAccess()).thenThrow(
        const LocationException(LocationFailure.backgroundPermissionRequired),
      );

      await cubit.approve('bk_1', guardUserId: 'u_1');

      expect(cubit.state.isFailure, isTrue);
      verifyNever(
        () => repository.updateSharedLocationStatus(
          bookingId: any(named: 'bookingId'),
          status: any(named: 'status'),
          reason: any(named: 'reason'),
        ),
      );
      verifyNever(
        () => tracker.start(
          bookingId: any(named: 'bookingId'),
          background: any(named: 'background'),
        ),
      );
    });

    test('a company approve skips the location check', () async {
      stub(SharedLocationStatus.approved);
      await cubit.approve('bk_1');
      verifyNever(() => location.ensureAlwaysAccess());
    });

    test('pause stops tracking', () async {
      stub(SharedLocationStatus.paused);
      await cubit.pause('bk_1');
      verify(() => tracker.stop('bk_1')).called(1);
    });
  });

  test('failure emits ApiFailure', () async {
    when(
      () => repository.updateSharedLocationStatus(
        bookingId: any(named: 'bookingId'),
        status: any(named: 'status'),
        reason: any(named: 'reason'),
      ),
    ).thenThrow(ApiException('boom'));

    await cubit.request('bk_1');
    expect(cubit.state.isFailure, isTrue);
  });
}
