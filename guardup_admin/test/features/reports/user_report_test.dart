import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/core/extensions/user_report.extension.dart';
import 'package:guardup_admin/features/reports/data/enums/user_report_reason.enum.dart';
import 'package:guardup_admin/features/reports/data/enums/user_report_status.enum.dart';
import 'package:guardup_admin/features/reports/data/models/user_report.model.dart';

void main() {
  test('parses a row with its parties and booking', () {
    final report = UserReportModel.fromJson({
      'id': 'r1',
      'reporter_id': 'u1',
      'reported_user_id': 'u2',
      'booking_id': 'b1',
      'reason': 'NO_SHOW',
      'status': 'IN_REVIEW',
      'reporter': {'id': 'u1', 'name': 'Asha', 'email': 'a@example.com'},
      'reported': {
        'id': 'u2',
        'name': 'Ravi',
        'email': 'r@example.com',
        'role': 'COMPANY',
        'company': {'id': 'c1', 'user_id': 'u2', 'company_name': 'Shield'},
      },
      'booking': {'id': 'b1', 'booking_number': 'BK-1', 'customer_id': 'u1'},
    });

    expect(report.reason, UserReportReason.noShow);
    expect(report.status, UserReportStatus.inReview);
    expect(report.reporter.reportName, 'Asha');
    expect(report.reported.reportName, 'Shield');
    expect(report.booking?.bookingNumber, 'BK-1');
  });

  test('survives deleted accounts and unknown values', () {
    final report = UserReportModel.fromJson({
      'id': 'r1',
      'reason': 'SOMETHING_NEW',
      'status': 'SOMETHING_NEW',
    });

    expect(report.reason, UserReportReason.other);
    expect(report.status, UserReportStatus.pending);
    expect(report.reported.reportName, 'Deleted account');
  });
}
