import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/app/theme/app_theme.dart';
import 'package:guardup_admin/features/admin_access/data/models/admin_session.model.dart';
import 'package:guardup_admin/features/admin_access/di/admin_access.providers.dart';
import 'package:guardup_admin/features/admin_access/presentation/controllers/admin_session.controller.dart';
import 'package:guardup_admin/features/reports/data/enums/user_report_status.enum.dart';
import 'package:guardup_admin/features/reports/data/models/report_message.model.dart';
import 'package:guardup_admin/features/reports/data/models/user_report.model.dart';
import 'package:guardup_admin/features/reports/di/user_report.providers.dart';
import 'package:guardup_admin/features/reports/presentation/screens/user_report_details.screen.dart';

UserReportModel _report(UserReportStatus status) => UserReportModel.fromJson({
  'id': 'r1',
  'reporter_id': 'u1',
  'reported_user_id': 'u2',
  'booking_id': 'b1',
  'reason': 'FRAUD',
  'status': status.apiValue,
  'description': 'Asked for cash',
  'reporter': {'id': 'u1', 'name': 'Asha', 'email': 'a@example.com'},
  'reported': {'id': 'u2', 'name': 'Ravi', 'email': 'r@example.com'},
  'booking': {'id': 'b1', 'booking_number': 'BK-1', 'customer_id': 'u1'},
});

class _SuperAdminSession extends AdminSessionController {
  @override
  AdminSession? build() => const AdminSession(isSuperAdmin: true);
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    UserReportStatus status,
    Size size,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminSessionControllerProvider.overrideWith(
            () => _SuperAdminSession(),
          ),
          userReportDetailsProvider('r1')
              .overrideWith((ref) async => _report(status)),
          reportedMessagesProvider('r1').overrideWith(
            (ref) async => [
              ReportMessageModel(
                messageId: 'm1',
                senderId: 'u2',
                message: 'Pay me in cash',
                sentAt: DateTime.utc(2026),
              ),
            ],
          ),
          relatedReportsProvider((
            userId: 'u2',
            excludeId: 'r1',
          )).overrideWith((ref) async => (data: <UserReportModel>[], total: 0)),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: UserReportDetailsScreen(reportId: 'r1')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('shows the report, its parties and the chat', (tester) async {
    await pump(tester, UserReportStatus.pending, const Size(900, 2400));

    expect(tester.takeException(), isNull);
    expect(find.text('Asked for cash'), findsOneWidget);
    expect(find.text('Pay me in cash'), findsOneWidget);
    expect(find.text('Ravi (reported)'), findsOneWidget);
    expect(find.text('Start Review'), findsOneWidget);
    expect(find.text('Dismiss'), findsOneWidget);
    expect(find.text('Action Taken'), findsOneWidget);
  });

  testWidgets('a closed report can only be reopened', (tester) async {
    await pump(tester, UserReportStatus.dismissed, const Size(420, 2400));

    expect(tester.takeException(), isNull);
    expect(find.text('Reopen'), findsOneWidget);
    expect(find.text('Dismiss'), findsNothing);
  });
}
