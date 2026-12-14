import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/features/promotions/presentation/widgets/promo_banner.widget.dart';
import 'package:guardup/gen/app_localizations.dart';

void main() {
  testWidgets('keeps one shape at any width without overflowing', (
    tester,
  ) async {
    for (final width in [240.0, 360.0, 700.0]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Center(
              child: SizedBox(
                width: width,
                child: PromoBanner(
                  title: 'A very long advertisement title ' * 3,
                  description: 'A very long description of the company ' * 4,
                  companyName: 'A very long security company name ' * 2,
                  onBookNow: () {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final size = tester.getSize(find.byType(PromoBanner));
      expect(size.width / size.height, closeTo(16 / 9, 0.001));
    }
  });
}
