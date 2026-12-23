import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/features/booking/presentation/models/tracked_point.dart';
import 'package:guardup/features/booking/presentation/widgets/tracking_marker.widget.dart';
import 'package:guardup/gen/app_localizations.dart';
import 'package:guardup/gen/assets.gen.dart';
import 'package:guardup/shared/widgets/sections/app_image.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final logo = find.byWidgetPredicate(
    (w) => w is AppImage && w.assetPath == Assets.images.appLogoMark.path,
  );

  Future<void> pump(
    WidgetTester tester, {
    String? imageUrl,
    bool isCustomer = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Center(
        child: TrackingMarker(
          point: TrackedPoint(
            id: 'p',
            name: 'Gus',
            position: const LatLng(1, 1),
            isCustomer: isCustomer,
            imageUrl: imageUrl,
          ),
          selected: false,
          onTap: () {},
        ),
      ),
    ),
  );

  testWidgets('a guard without a photo shows the logo', (tester) async {
    await pump(tester);
    expect(logo, findsOneWidget);
    await pump(tester, imageUrl: '');
    expect(logo, findsOneWidget);
  });

  testWidgets('a photo shows the logo while loading and when it fails', (
    tester,
  ) async {
    await pump(tester, imageUrl: 'https://example.com/a.jpg');
    final photo = tester.widget<AppImage>(
      find.byWidgetPredicate((w) => w is AppImage && w.imageUrl != null),
    );
    expect(photo.placeholder, isNotNull);
    expect(photo.errorWidget.runtimeType, photo.placeholder.runtimeType);
    expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
  });

  testWidgets('the customer keeps the person icon', (tester) async {
    await pump(tester, isCustomer: true);
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    expect(logo, findsNothing);
  });
}
