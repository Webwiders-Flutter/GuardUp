import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/services/location/geolocator_location.service.dart';
import 'package:guardup/features/booking/data/services/live_location_tracker.service.dart';
import 'package:guardup/features/booking/bloc/location_sharing_resume/location_sharing_resume_cubit.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepo extends Mock implements BookingRepository {}

class _MockLocation extends Mock implements GeolocatorLocationService {}

class _MockTracker extends Mock implements LiveLocationTracker {}

void main() {
  late _MockRepo repo;
  late _MockLocation location;
  late _MockTracker tracker;
  late LocationSharingResumeCubit cubit;

  setUpAll(() {
    registerFallbackValue(
      const BackgroundLocationConfig(
        notificationTitle: '',
        notificationText: '',
      ),
    );
  });

  setUp(() {
    repo = _MockRepo();
    location = _MockLocation();
    tracker = _MockTracker();
    when(() => tracker.stopAll()).thenAnswer((_) async {});
    when(() => repo.stopMyLocationSharing()).thenAnswer((_) async => 1);
    cubit = LocationSharingResumeCubit(
      repo,
      location: location,
      tracker: tracker,
      getUserId: () => 'u_1',
    );
  });

  tearDown(() async => cubit.close());

  void startsFor(List<String> ids) =>
      when(() => repo.getMySharingBookingIds()).thenAnswer((_) async => ids);

  void verifyNeverStarted() => verifyNever(
    () => tracker.start(
      bookingId: any(named: 'bookingId'),
      background: any(named: 'background'),
    ),
  );

  test('nothing is shared: nothing starts, nothing is asked', () async {
    startsFor([]);
    await cubit.check();
    expect(cubit.state.phase, LocationResumePhase.idle);
    verifyNeverStarted();
  });

  test(
    'shared with access ready: tracking resumes for every booking',
    () async {
      startsFor(['b1', 'b2']);
      when(() => location.checkAccess())
          .thenAnswer((_) async => LocationAccess.grantedAlways);
      await cubit.check();
      expect(cubit.state.phase, LocationResumePhase.active);
      for (final id in ['b1', 'b2']) {
        verify(
          () => tracker.start(
            bookingId: id,
            background: any(named: 'background'),
          ),
        ).called(1);
      }
    },
  );

  test('shared but location is off: asks instead of starting', () async {
    startsFor(['b1']);
    when(() => location.checkAccess())
        .thenAnswer((_) async => LocationAccess.serviceDisabled);
    await cubit.check();
    expect(cubit.state.phase, LocationResumePhase.accessNeeded);
    verifyNeverStarted();
    verifyNever(() => repo.stopMyLocationSharing());
  });

  test('declining stops sharing on every booking', () async {
    await cubit.stopSharing();
    expect(cubit.state.phase, LocationResumePhase.stopped);
    verify(() => tracker.stopAll()).called(1);
    verify(() => repo.stopMyLocationSharing()).called(1);
  });

  test(
    'allow: granted resumes, refused dialog stops, settings are offered',
    () async {
      startsFor(['b1']);
      when(() => location.checkAccess())
          .thenAnswer((_) async => LocationAccess.denied);
      await cubit.check();

      when(() => location.ensureAlwaysAccess()).thenAnswer((_) async {});
      await cubit.allow();
      expect(cubit.state.phase, LocationResumePhase.active);

      when(() => location.ensureAlwaysAccess())
          .thenThrow(const LocationException(LocationFailure.permissionDenied));
      await cubit.allow();
      expect(cubit.state.phase, LocationResumePhase.stopped);

      when(() => location.ensureAlwaysAccess()).thenThrow(
        const LocationException(LocationFailure.backgroundPermissionRequired),
      );
      await cubit.allow();
      expect(cubit.state.phase, LocationResumePhase.settingsNeeded);
    },
  );

  test('back from settings: still no access stops sharing', () async {
    when(() => location.checkAccess())
        .thenAnswer((_) async => LocationAccess.granted);
    await cubit.recheck();
    expect(cubit.state.phase, LocationResumePhase.stopped);
    verify(() => repo.stopMyLocationSharing()).called(1);
  });
}
