import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/app/theme/app_theme.dart';
import 'package:guardup_admin/features/promotions/data/models/promotion.model.dart';
import 'package:guardup_admin/features/promotions/presentation/widgets/ad_summary_card.widget.dart';
import 'package:guardup_admin/shared/widgets/feedbacks/widgets/app_file_viewer.dart';
import 'package:guardup_admin/shared/widgets/sections/app_image.dart';

void main() {
  final promotion = PromotionModel(
    id: '1',
    companyId: '2',
    bannerUrl: 'https://example.com/banner.jpg',
    title:
        'A very long ad title that cannot fit on two lines of this card ' * 2,
    description: 'A long description. ' * 20,
    startDate: DateTime(2026),
    endDate: DateTime(2026, 1, 7),
    suspensionReason: 'Misleading offer',
  );

  Future<void> pumpCard(WidgetTester tester, double width) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
            width: width,
            child: AdSummaryCard(promotion: promotion),
          ),
        ),
      ),
    ),
  );

  testWidgets('shortens long text beside the banner', (tester) async {
    await pumpCard(tester, 360);

    expect(tester.takeException(), isNull);
    expect(find.text('Show more'), findsNWidgets(2));
    expect(find.text('Book Now'), findsNothing);
    expect(
      tester.getTopRight(find.byType(AppImage)).dx,
      lessThan(tester.getTopLeft(find.text(promotion.title)).dx),
    );
  });

  testWidgets('opens the banner full screen when tapped', (tester) async {
    await pumpCard(tester, 600);

    await tester.tap(find.byType(AppImage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AppFileViewer), findsOneWidget);
  });
}
