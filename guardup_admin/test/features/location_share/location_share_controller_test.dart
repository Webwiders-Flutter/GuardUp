import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/core/services/location/browser_location.service.dart';
import 'package:guardup_admin/features/location_share/data/enums/location_share_link_state.enum.dart';
import 'package:guardup_admin/features/location_share/data/models/location_share_info.model.dart';
import 'package:guardup_admin/features/location_share/data/repositories/location_share.repository.dart';
import 'package:guardup_admin/features/location_share/di/location_share.providers.dart';
import 'package:guardup_admin/features/location_share/presentation/controllers/location_share.controller.dart';

class _FakeRepository implements LocationShareRepository {
  LocationShareInfo info = const LocationShareInfo(
    state: LocationShareLinkState.active,
    bookingNumber: 'BK-1',
  );
  Object? infoError;
  Object? pushError;
  int active = 1;
  final pushes = <(double, double)>[];

  @override
  Future<LocationShareInfo> getInfo(String token) async {
    if (infoError != null) throw infoError!;
    return info;
  }

  @override
  Future<int> pushLocation({
    required String token,
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    if (pushError != null) throw pushError!;
    pushes.add((latitude, longitude));
    return active;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLocation extends BrowserLocationService {
  _FakeLocation();

  LocationAccess access = LocationAccess.granted;
  final fixes = StreamController<LocationFix>.broadcast();
  final screenOn = <bool>[];

  @override
  Future<LocationAccess> ensureAccess() async => access;

  @override
  Stream<LocationFix> watch() => fixes.stream;

  @override
  Future<void> keepScreenOn(bool on) async => screenOn.add(on);
}

void main() {
  late _FakeRepository repository;
  late _FakeLocation location;
  late ProviderContainer container;
  const token = 'tok';

  final provider = locationShareControllerProvider(token);

  setUp(() {
    repository = _FakeRepository();
    location = _FakeLocation();
    container = ProviderContainer.test(
      overrides: [
        locationShareRepositoryProvider.overrideWithValue(repository),
        browserLocationServiceProvider.overrideWithValue(location),
        locationShareIntervalProvider.overrideWithValue(Duration.zero),
      ],
    );
    container.listen(provider, (_, _) {});
  });

  LocationShareState read() => container.read(provider);
  LocationShareController notifier() => container.read(provider.notifier);
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  const fix = LocationFix(latitude: 12.9, longitude: 77.6, accuracy: 8);

  test('an active link waits for the guard to tap Start', () async {
    await settle();
    expect(read().phase, LocationSharePhase.ready);
    expect(read().info?.bookingNumber, 'BK-1');
    expect(repository.pushes, isEmpty);
  });

  test('ended and unknown links show their own message', () async {
    repository.info = const LocationShareInfo(
      state: LocationShareLinkState.ended,
    );
    await notifier().load();
    expect(read().phase, LocationSharePhase.ended);

    repository.info = const LocationShareInfo(
      state: LocationShareLinkState.invalid,
    );
    await notifier().load();
    expect(read().phase, LocationSharePhase.invalid);

    expect(
      LocationShareLinkState.fromApi('weird'),
      LocationShareLinkState.invalid,
    );
  });

  test('a failed lookup can be retried', () async {
    repository.infoError = Exception('offline');
    await notifier().load();
    expect(read().phase, LocationSharePhase.failed);

    repository.infoError = null;
    await notifier().load();
    expect(read().phase, LocationSharePhase.ready);
  });

  test('refused permission or GPS off never starts sharing', () async {
    await settle();
    location.access = LocationAccess.deniedForever;
    await notifier().start();
    expect(read().phase, LocationSharePhase.permissionDenied);

    location.access = LocationAccess.serviceDisabled;
    await notifier().start();
    expect(read().phase, LocationSharePhase.serviceDisabled);
    expect(location.screenOn, isNot(contains(true)));
  });

  test('Start sends each fix and keeps the screen on', () async {
    await settle();
    await notifier().start();
    expect(read().phase, LocationSharePhase.sharing);
    expect(location.screenOn, [true]);

    location.fixes.add(fix);
    await settle();
    expect(repository.pushes, [(12.9, 77.6)]);
    expect(read().lastSentAt, isNotNull);
  });

  test('the server saying 0 active ends sharing', () async {
    await settle();
    await notifier().start();
    repository.active = 0;
    location.fixes.add(fix);
    await settle();
    expect(read().phase, LocationSharePhase.ended);
    expect(location.screenOn.last, isFalse);
  });

  test('a failed send is retried on the next fix, sharing continues', () async {
    await settle();
    await notifier().start();
    repository.pushError = Exception('offline');
    location.fixes.add(fix);
    await settle();
    expect(read().phase, LocationSharePhase.sharing);
    expect(read().sendFailing, isTrue);

    repository.pushError = null;
    location.fixes.add(fix);
    await settle();
    expect(read().sendFailing, isFalse);
  });

  test('fixes closer than the interval are not sent', () async {
    final slow = ProviderContainer.test(
      overrides: [
        locationShareRepositoryProvider.overrideWithValue(repository),
        browserLocationServiceProvider.overrideWithValue(location),
        locationShareIntervalProvider.overrideWithValue(
          const Duration(minutes: 1),
        ),
      ],
    );
    slow.listen(provider, (_, _) {});
    await settle();
    await slow.read(provider.notifier).start();
    location.fixes
      ..add(fix)
      ..add(fix);
    await settle();
    expect(repository.pushes, hasLength(1));
  });

  test('Stop releases the stream and the screen; Start resumes', () async {
    await settle();
    await notifier().start();
    await notifier().stop();
    expect(read().phase, LocationSharePhase.ready);
    expect(location.screenOn.last, isFalse);

    location.fixes.add(fix);
    await settle();
    expect(repository.pushes, isEmpty);
  });
}
