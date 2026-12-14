import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/features/promotions/data/models/ad_run.model.dart';
import 'package:guardup_admin/app/theme/app_theme.dart';
import 'package:guardup_admin/features/promotions/data/repositories/promotion.repository.dart';
import 'package:guardup_admin/features/promotions/di/promotion.providers.dart';
import 'package:guardup_admin/features/promotions/presentation/screens/promotion.form.dart';
import 'package:guardup_admin/features/users/data/models/company.model.dart';
import 'package:guardup_admin/gen/app_localizations.dart';

class _FakeRepository implements PromotionRepository {
  @override
  Future<List<AdRun>> getUnexpiredRuns(String companyId) async => [
    (start: DateTime(2026, 12, 20), end: DateTime(2026, 12, 22)),
  ];

  @override
  Future<({List<CompanyModel> data, int total})> getActiveCompanies({
    required int page,
    required int pageSize,
    String? search,
  }) async => (
    data: [const CompanyModel(id: '1', userId: 'u', companyName: 'Acme')],
    total: 1,
  );

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The focused search field keeps scheduling frames, so wait a fixed time.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('picks a company and lists its taken dates', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          promotionRepositoryProvider.overrideWithValue(_FakeRepository()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(width: 420, child: PromotionFormScreen()),
            ),
          ),
        ),
      ),
    );

    await tester.tap(
      find.text('Search and select a company'),
      warnIfMissed: false,
    );
    await settle(tester);
    await tester.tap(find.text('Acme'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Acme'), findsOneWidget);
    expect(find.textContaining('Dates already taken'), findsOneWidget);
  });
}
