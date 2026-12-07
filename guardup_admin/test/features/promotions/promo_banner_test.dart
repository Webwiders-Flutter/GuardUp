import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/app/theme/app_theme.dart';
import 'package:guardup_admin/features/promotions/presentation/widgets/promo_banner.widget.dart';

void main() {
  testWidgets('fits long text in a narrow side panel', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 340,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: PromoBanner(
                  image: const ColoredBox(color: Colors.grey),
                  title: 'A very long ad title that cannot fit on one line',
                  description: 'A long description. ' * 10,
                  companyName: 'A security company with a long name',
                  onBookNow: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Book Now'), findsOneWidget);
  });
}
