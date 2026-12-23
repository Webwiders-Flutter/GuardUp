import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/app/theme/app_theme.dart';
import 'package:guardup_admin/features/location_view/data/enums/location_view_link_state.enum.dart';
import 'package:guardup_admin/features/location_view/data/models/location_view_info.model.dart';
import 'package:guardup_admin/features/location_view/data/repositories/location_view.repository.dart';
import 'package:guardup_admin/features/location_view/di/location_view.providers.dart';
import 'package:guardup_admin/features/location_view/presentation/screens/location_view.screen.dart';
import 'package:guardup_admin/gen/app_localizations.dart';
import 'package:guardup_admin/shared/widgets/misc/app_logo.dart';
import 'package:guardup_admin/shared/widgets/sections/app_image.dart';

class _FakeRepository implements LocationViewRepository {
  LocationViewInfo info = const LocationViewInfo(
    state: LocationViewLinkState.active,
  );
  Object? error;
  int reads = 0;

  @override
  Future<LocationViewInfo> getInfo(String token) async {
    reads++;
    if (error != null) throw error!;
    return info;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

LocationViewInfo _info(LocationViewLinkState state) =>
    LocationViewInfo(state: state);

void main() {
  const interval = Duration(seconds: 8);
  late _FakeRepository repository;

  // The header has a logo too, outside the map.
  final marker = find.descendant(
    of: find.byType(FlutterMap),
    matching: find.byType(AppLogo),
  );

  setUp(() => repository = _FakeRepository());

  test('the answer is parsed; an unknown state shows nothing', () {
    final info = LocationViewInfo.fromJson({
      'state': 'active',
      'guards': [
        {
          'name': 'Gus',
          'photo_url': 'https://example.com/a.jpg',
          'lat': 12,
          'lng': 76.5,
          'updated_at': '2026-12-23T10:00:00+00:00',
        },
        {'name': 'Ana', 'lat': null, 'lng': null, 'updated_at': null},
      ],
    });
    expect(info.state, LocationViewLinkState.active);
    expect(info.guards.first.lat, 12.0);
    expect(info.guards.first.updatedAt, DateTime.utc(2026, 12, 23, 10));
    expect(info.guards.first.photoUrl, 'https://example.com/a.jpg');
    expect(info.guards.last.photoUrl, isNull);
    expect(info.guards.last.lat, isNull);
    expect(info.guards.last.updatedAt, isNull);

    expect(
      LocationViewInfo.fromJson({'state': 'weird'}).state,
      LocationViewLinkState.invalid,
    );
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(360, 740)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationViewRepositoryProvider.overrideWithValue(repository),
          locationViewIntervalProvider.overrideWithValue(interval),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const LocationViewScreen(token: 'tok'),
        ),
      ),
    );
  }

  /// Leaves the page, which must stop the polling timer.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    final reads = repository.reads;
    await tester.pump(interval * 3);
    expect(repository.reads, reads);
  }

  testWidgets('the map shows a guard once a position arrives', (tester) async {
    repository.info = const LocationViewInfo(
      state: LocationViewLinkState.active,
      guards: [ViewedGuard(name: 'Gus Guard')],
    );
    await open(tester);
    await tester.pump();
    await tester.pump();
    expect(find.text('Waiting for the location…'), findsOneWidget);
    expect(marker, findsNothing);

    repository.info = LocationViewInfo(
      state: LocationViewLinkState.active,
      guards: [
        ViewedGuard(
          name: 'Gus Guard',
          lat: 12.9,
          lng: 77.6,
          updatedAt: DateTime.now(),
        ),
      ],
    );
    await tester.pump(interval);
    await tester.pump();
    await tester.pump();
    expect(find.text('Gus Guard'), findsOneWidget);
    expect(find.text('Updated a moment ago'), findsOneWidget);
    expect(marker, findsOneWidget);

    // Tapping a marker says who it is.
    await tester.tap(marker);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Gus Guard'), findsNWidgets(2));

    // The map moved to the guard.
    final center = tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .camera
        .center;
    expect(center.latitude, closeTo(12.9, 0.001));
    expect(center.longitude, closeTo(77.6, 0.001));
    await close(tester);
  });

  testWidgets('a photo is shown, with the logo until it loads', (tester) async {
    repository.info = const LocationViewInfo(
      state: LocationViewLinkState.active,
      guards: [
        ViewedGuard(
          name: 'Gus Guard',
          photoUrl: 'https://example.com/a.jpg',
          lat: 12.9,
          lng: 77.6,
        ),
      ],
    );
    await open(tester);
    await tester.pump();
    await tester.pump();
    final photo = tester.widget<AppImage>(find.byType(AppImage));
    expect(photo.imageUrl, 'https://example.com/a.jpg');
    expect(photo.errorWidget, isNotNull);
    expect(marker, findsOneWidget);
    await close(tester);
  });

  testWidgets('a failed refresh keeps the map and tries again', (tester) async {
    repository.info = const LocationViewInfo(
      state: LocationViewLinkState.active,
      guards: [ViewedGuard(name: 'Gus Guard')],
    );
    await open(tester);
    await tester.pump();
    repository.error = Exception('offline');
    await tester.pump(interval);
    await tester.pump();
    expect(find.text('Gus Guard'), findsOneWidget);
    expect(find.textContaining('No connection'), findsOneWidget);

    repository.error = null;
    await tester.pump(interval);
    await tester.pump();
    expect(find.textContaining('No connection'), findsNothing);
    await close(tester);
  });

  testWidgets('paused keeps asking, ended stops', (tester) async {
    repository.info = _info(LocationViewLinkState.paused);
    await open(tester);
    await tester.pump();
    expect(find.text('Sharing is paused'), findsOneWidget);

    repository.info = _info(LocationViewLinkState.ended);
    await tester.pump(interval);
    await tester.pump();
    expect(find.text('This booking has ended'), findsOneWidget);

    final reads = repository.reads;
    await tester.pump(interval * 3);
    expect(repository.reads, reads);
  });

  testWidgets('a stopped link says so and stops asking', (tester) async {
    repository.info = _info(LocationViewLinkState.invalid);
    await open(tester);
    await tester.pump();
    expect(find.text('This link is no longer valid'), findsOneWidget);
    await tester.pump(interval * 3);
    expect(repository.reads, 1);
  });

  testWidgets('a failed first read can be retried', (tester) async {
    repository.error = Exception('offline');
    await open(tester);
    await tester.pump();
    expect(find.textContaining("Couldn't open this link"), findsOneWidget);

    repository
      ..error = null
      ..info = _info(LocationViewLinkState.paused);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Sharing is paused'), findsOneWidget);
    await close(tester);
  });
}
